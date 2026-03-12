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
export QMname=$1
##oc project $TARGET_NAMESPACE
####
##    NOTE:  Make sure to logon to the recovery openshift cluster
####
# Query Cluster 1 without changing context
if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
  export CURRENT_ROLE=$(oc get QueueManager $QMname -n $TARGET_NAMESPACE --server=${OCP_CLUSTER1} --token=${OCP_CLUSTER1_TOKEN} -o jsonpath='{.spec.queueManager.availability.nativeHAGroups.local.role}' 2>/dev/null)
else
  # Temporarily login, get info, but don't change default context
  CURRENT_CONTEXT=$(oc config current-context 2>/dev/null)
  oc login ${OCP_CLUSTER1} -u ${OCP_CLUSTER_USER1} -p ${OCP_CLUSTER_PASSWORD1} > /dev/null 2>&1
  export CURRENT_ROLE=$(oc get QueueManager $QMname -n $TARGET_NAMESPACE -o jsonpath='{.spec.queueManager.availability.nativeHAGroups.local.role}' 2>/dev/null)
  # Restore original context if it existed
  if [ ! -z "$CURRENT_CONTEXT" ]; then
    oc config use-context "$CURRENT_CONTEXT" > /dev/null 2>&1
  fi
fi
echo "Cluster 1 - Role is: ${bold}${CURRENT_ROLE}${normal}"

echo ""
# Query Cluster 2 without changing context
if [ ! -z "$OCP_CLUSTER2_TOKEN" ]; then
  export CURRENT_ROLE=$(oc get QueueManager $QMname -n $TARGET_NAMESPACE --server=${OCP_CLUSTER2} --token=${OCP_CLUSTER2_TOKEN} -o jsonpath='{.spec.queueManager.availability.nativeHAGroups.local.role}' 2>/dev/null)
else
  # Temporarily login, get info, but don't change default context
  CURRENT_CONTEXT=$(oc config current-context 2>/dev/null)
  oc login ${OCP_CLUSTER2} -u ${OCP_CLUSTER_USER2} -p ${OCP_CLUSTER_PASSWORD2} > /dev/null 2>&1
  export CURRENT_ROLE=$(oc get QueueManager $QMname -n $TARGET_NAMESPACE -o jsonpath='{.spec.queueManager.availability.nativeHAGroups.local.role}' 2>/dev/null)
  # Restore original context if it existed
  if [ ! -z "$CURRENT_CONTEXT" ]; then
    oc config use-context "$CURRENT_CONTEXT" > /dev/null 2>&1
  fi
fi
echo "Cluster 2 - Role is: ${bold}${CURRENT_ROLE}${normal}"

echo "done."
