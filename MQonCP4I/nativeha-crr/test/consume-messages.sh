
#!/bin/bash

# Source setup.properties from the correct location
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$SCRIPT_DIR/../../setup.properties"

export TARGET_NAMESPACE=$TARGET_NAMESPACE
export QMInstance=$QMInstance
export QMname=$QMname
export APPQ=APPQ

# Flag for clean exit
RUNNING=true
TOTAL_CONSUMED=0

# Cleanup function
cleanup() {
  RUNNING=false
  echo ""
  echo "========================================="
  echo "Consumer stopped."
  echo "Total messages consumed: $TOTAL_CONSUMED"
  echo "========================================="
  exit 0
}
trap cleanup SIGINT SIGTERM

# Function to get active pod from a specific cluster
get_active_pod_from_cluster() {
  local cluster_token=$1
  local cluster_server=$2
  
  # Login to the cluster
  oc login --token=$cluster_token --server=$cluster_server > /dev/null 2>&1
  oc project $TARGET_NAMESPACE > /dev/null 2>&1
  
  # Get all running pods and check which one has an active queue manager
  local pods=$(oc get pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --field-selector=status.phase=Running -o name 2>/dev/null | sed 's|pod/||')
  
  for pod in $pods; do
    # Check if pod is ready (1/1)
    local ready=$(oc get pod $pod -n $TARGET_NAMESPACE -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
    if [ "$ready" = "true" ]; then
      # Check if the queue manager in this pod is actually Running (not Replica)
      local qm_status=$(oc exec -n $TARGET_NAMESPACE $pod -- dspmq 2>/dev/null | grep "STATUS" | grep -v "Replica" | grep -v "Recovery group leader")
      if [ -n "$qm_status" ]; then
        echo "$pod"
        return 0
      fi
    fi
  done
  
  return 1
}

# Function to get active pod from either cluster
get_active_pod() {
  local pod
  
  # Try Cluster 1 first
  pod=$(get_active_pod_from_cluster "$OCP_CLUSTER1_TOKEN" "$OCP_CLUSTER1")
  if [ -n "$pod" ]; then
    CURRENT_CLUSTER="Cluster 1"
    echo "$pod"
    return 0
  fi
  
  # Try Cluster 2
  pod=$(get_active_pod_from_cluster "$OCP_CLUSTER2_TOKEN" "$OCP_CLUSTER2")
  if [ -n "$pod" ]; then
    CURRENT_CLUSTER="Cluster 2"
    echo "$pod"
    return 0
  fi
  
  return 1
}

# Get initial active pod (will login to correct cluster)
CURRENT_CLUSTER=""
ACTIVE_POD=$(get_active_pod)

if [ -z "$ACTIVE_POD" ]; then
  echo "ERROR: No active pod found for $QMInstance in namespace $TARGET_NAMESPACE on either cluster"
  exit 1
fi

echo "========================================="
echo "  MQ Message Stream Consumer (HA-Aware)"
echo "========================================="
echo "Active cluster: $CURRENT_CLUSTER"
echo "Active pod: $ACTIVE_POD"
echo "Queue Manager: $QMname"
echo "Queue: $APPQ"
echo ""
echo "Waiting for messages... Press Ctrl+C to stop."
echo "NOTE: Will automatically reconnect on CRR failover"
echo "========================================="
echo ""

# Counter for periodic active pod checks
CHECK_COUNTER=0
CHECK_INTERVAL=10  # Check for new active pod every 10 messages

# Continuously watch for and consume messages
while $RUNNING; do
  # Periodically check if active pod has changed (e.g., after role switch)
  CHECK_COUNTER=$((CHECK_COUNTER + 1))
  if [ $CHECK_COUNTER -ge $CHECK_INTERVAL ]; then
    CHECK_COUNTER=0
    NEW_POD=$(get_active_pod)
    if [ -n "$NEW_POD" ] && [ "$NEW_POD" != "$ACTIVE_POD" ]; then
      echo "[$(date '+%H:%M:%S')] 🔄 Role switch detected! Switching to $CURRENT_CLUSTER - pod: $NEW_POD"
      ACTIVE_POD=$NEW_POD
    fi
  fi
  
  # Get one message directly - dmpmqmsg will wait if no messages
  TMPFILE="/tmp/mq_msg_$$.txt"
  
  # Use dmpmqmsg to get one message
  OUTPUT=$(oc exec -n $TARGET_NAMESPACE $ACTIVE_POD -- bash -c "dmpmqmsg -m $QMname -I $APPQ -f $TMPFILE -dA -r1 -w 2 >/dev/null 2>&1 && cat $TMPFILE 2>/dev/null && rm -f $TMPFILE" 2>&1)
  
  # Check for pod/connection failures
  if echo "$OUTPUT" | grep -q "error: Internal error\|error: unable to upgrade connection\|container not found\|MQCONN ended with reason code 2059\|MQCONN ended with reason code 2543"; then
    echo "⚠️  Connection lost! Detecting new active pod..."
    
    # Wait a moment for failover to complete
    sleep 3
    
    # Get new active pod (will check both clusters)
    NEW_POD=$(get_active_pod)
    
    if [ -z "$NEW_POD" ]; then
      echo "⏳ No active pod available yet. Waiting for failover..."
      sleep 5
      continue
    fi
    
    if [ "$NEW_POD" != "$ACTIVE_POD" ]; then
      echo "✅ Failover detected! Connected to $CURRENT_CLUSTER - pod: $NEW_POD"
      ACTIVE_POD=$NEW_POD
    fi
    
    # Continue to next iteration to try with new pod
    continue
  fi
  
  # Extract the message
  MESSAGE=$(echo "$OUTPUT" | grep '^S "' | sed 's/^S "//' | sed 's/"$//')
  
  if [ -n "$MESSAGE" ]; then
    TOTAL_CONSUMED=$((TOTAL_CONSUMED + 1))
    echo "[$(date '+%H:%M:%S')] <<< Consumed: $MESSAGE"
  else
    # No message received, small delay before trying again
    sleep 0.5
  fi
done
