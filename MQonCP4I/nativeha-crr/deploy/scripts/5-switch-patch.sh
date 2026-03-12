#! /bin/bash
#
# This script will check the Role of each cluster and then switch them for controlled failover 
#
source ../../setup.properties
#
textreset=$(tput sgr0) # reset the foreground colour
red=$(tput setaf 1)
green=$(tput setaf 2) 
yellow=$(tput setaf 3) 
bold=$(tput bold)
normal=$(tput sgr0)
#
export HA_DIR_DEPLOY="nativeha-crr/deploy"
export TARGET_NAMESPACE=$2
export QMInstance=$1
##oc project $TARGET_NAMESPACE
####
##    NOTE:  Make sure to logon to the recovery openshift cluster
####
# Logon to the Live Cluster
echo "Logon to OpenShift Cluster 1"
# Use token-based authentication if available, otherwise fall back to username/password
if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
  oc login --token=${OCP_CLUSTER1_TOKEN} --server=${OCP_CLUSTER1} > /dev/null 2>&1
else
  oc login ${OCP_CLUSTER1} -u ${OCP_CLUSTER_USER1} -p ${OCP_CLUSTER_PASSWORD1} > /dev/null 2>&1
fi

export CURRENT_ROLE=$(oc get QueueManager $QMInstance -o jsonpath='{.spec.queueManager.availability.nativeHAGroups.local.role}')
echo "Cluster 1 - Role is: ${bold}${CURRENT_ROLE}${normal}"

if [[ "$CURRENT_ROLE" == "Recovery" ]]; then
   export ROLE="Live"
   export GROUP_NAME="live_group"
   export REMOTE_GROUP_NAME="recovery_group"
else
   export ROLE="Recovery"
   export GROUP_NAME="recovery_group"
   export REMOTE_GROUP_NAME="live_group"
fi
( echo "cat <<EOF" ; cat 5-switch-roles-template.yaml ; echo EOF ) | sh > 5-switch-roles-cluster1.yaml
echo "switch cluster 1"
echo "Switching Role on Cluster 1 from ${bold}${CURRENT_ROLE}${normal} to ${bold}${ROLE}${normal}"
./scripts/5-live-switch-patch.sh $QMInstance

echo ""
# Logon to the Recovery cluster
echo "Logon to OpenShift Cluster 2"
# Use token-based authentication if available, otherwise fall back to username/password
if [ ! -z "$OCP_CLUSTER2_TOKEN" ]; then
  oc login --token=${OCP_CLUSTER2_TOKEN} --server=${OCP_CLUSTER2} > /dev/null 2>&1
else
  oc login ${OCP_CLUSTER2} -u ${OCP_CLUSTER_USER2} -p ${OCP_CLUSTER_PASSWORD2} > /dev/null 2>&1
fi

export CURRENT_ROLE=$(oc get QueueManager $QMInstance -o jsonpath='{.spec.queueManager.availability.nativeHAGroups.local.role}')
echo "Cluster 2 - Role is: ${bold}${CURRENT_ROLE}${normal}"

if [[ "$CURRENT_ROLE" == "Recovery" ]]; then
   export ROLE="Live"
   export GROUP_NAME="live_group"
   export REMOTE_GROUP_NAME="recovery_group"
else
   export ROLE="Recovery"
   export GROUP_NAME="recovery_group"
   export REMOTE_GROUP_NAME="live_group"
fi
( echo "cat <<EOF" ; cat 5-switch-roles-template.yaml ; echo EOF ) | sh > 5-switch-roles-cluster2.yaml
echo "switch cluster 2"
echo "Switching Role on Cluster 2 from ${bold}${CURRENT_ROLE}${normal} to ${bold}${ROLE}${normal}"

./scripts/5-recovery-switch-patch.sh $QMInstance

echo ""
echo "Restarting pods to apply new role configuration..."

# Delete pods on Cluster 1 to force restart with new role
if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
  oc login --token=${OCP_CLUSTER1_TOKEN} --server=${OCP_CLUSTER1} > /dev/null 2>&1
else
  oc login ${OCP_CLUSTER1} -u ${OCP_CLUSTER_USER1} -p ${OCP_CLUSTER_PASSWORD1} > /dev/null 2>&1
fi
echo "Restarting Cluster 1 pods..."
oc delete pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --wait=false > /dev/null 2>&1

# Delete pods on Cluster 2 to force restart with new role
if [ ! -z "$OCP_CLUSTER2_TOKEN" ]; then
  oc login --token=${OCP_CLUSTER2_TOKEN} --server=${OCP_CLUSTER2} > /dev/null 2>&1
else
  oc login ${OCP_CLUSTER2} -u ${OCP_CLUSTER_USER2} -p ${OCP_CLUSTER_PASSWORD2} > /dev/null 2>&1
fi
echo "Restarting Cluster 2 pods..."
oc delete pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --wait=false > /dev/null 2>&1

echo "Waiting for pods to restart and queue managers to become ready..."
echo "This may take 2-3 minutes for queue managers to fully initialize..."
sleep 60

# Wait for the new Live cluster to be Running and accepting connections
if [[ "$ROLE" == "Live" ]]; then
  echo "Waiting for Cluster 2 queue manager to accept connections..."
  
  # First wait for status to be Running
  for i in {1..30}; do
    STATUS=$(oc get queuemanager $QMInstance -o jsonpath='{.status.phase}' 2>/dev/null)
    if [ "$STATUS" = "Running" ]; then
      echo "  Queue manager status is Running, verifying connection readiness..."
      break
    fi
    echo "  Attempt $i/30: Status=$STATUS, waiting..."
    sleep 5
  done
  
  # Now verify it's actually accepting connections by testing with a ready pod
  for i in {1..60}; do
    # Find a ready pod
    READY_POD=$(oc get pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --field-selector=status.phase=Running -o name 2>/dev/null | sed 's|pod/||' | head -1)
    if [ -n "$READY_POD" ]; then
      # Try to connect to the queue manager
      TEST_RESULT=$(oc exec -n $TARGET_NAMESPACE $READY_POD -- bash -c "echo 'test' | timeout 5 /opt/mqm/samp/bin/amqsput APPQ $QMname" 2>&1 || true)
      if echo "$TEST_RESULT" | grep -q "Sample AMQSPUT0 end"; then
        echo "${green}✓${normal} Cluster 2 queue manager is ready and accepting connections"
        break
      fi
    fi
    echo "  Attempt $i/60: Testing connection readiness..."
    sleep 3
  done
else
  # Cluster 1 became Live
  if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
    oc login --token=${OCP_CLUSTER1_TOKEN} --server=${OCP_CLUSTER1} > /dev/null 2>&1
  else
    oc login ${OCP_CLUSTER1} -u ${OCP_CLUSTER_USER1} -p ${OCP_CLUSTER_PASSWORD1} > /dev/null 2>&1
  fi
  echo "Waiting for Cluster 1 queue manager to accept connections..."
  
  # First wait for status to be Running
  for i in {1..30}; do
    STATUS=$(oc get queuemanager $QMInstance -o jsonpath='{.status.phase}' 2>/dev/null)
    if [ "$STATUS" = "Running" ]; then
      echo "  Queue manager status is Running, verifying connection readiness..."
      break
    fi
    echo "  Attempt $i/30: Status=$STATUS, waiting..."
    sleep 5
  done
  
  # Now verify it's actually accepting connections by testing with a ready pod
  for i in {1..60}; do
    # Find a ready pod
    READY_POD=$(oc get pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --field-selector=status.phase=Running -o name 2>/dev/null | sed 's|pod/||' | head -1)
    if [ -n "$READY_POD" ]; then
      # Try to connect to the queue manager
      TEST_RESULT=$(oc exec -n $TARGET_NAMESPACE $READY_POD -- bash -c "echo 'test' | timeout 5 /opt/mqm/samp/bin/amqsput APPQ $QMname" 2>&1 || true)
      if echo "$TEST_RESULT" | grep -q "Sample AMQSPUT0 end"; then
        echo "${green}✓${normal} Cluster 1 queue manager is ready and accepting connections"
        break
      fi
    fi
    echo "  Attempt $i/60: Testing connection readiness..."
    sleep 3
  done
fi

echo "${green}${bold}Role switch completed successfully!${normal}"
