#!/bin/bash

# Source setup.properties from the correct location
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$SCRIPT_DIR/../../setup.properties"

export TARGET_NAMESPACE=$TARGET_NAMESPACE
export QMInstance=$QMInstance
export QMname=$QMname
export APPQ=APPQ
export MSG_COUNT=${1:-100}
export MSG_DELAY=${2:-1}  # seconds between messages
export RECONNECT_DELAY=5  # seconds to wait before reconnection attempt

# Flag for clean exit
RUNNING=true
TOTAL_SENT=0

# Cleanup function
cleanup() {
  RUNNING=false
  echo ""
  echo "========================================="
  echo "Producer stopped."
  echo "Total messages sent: $TOTAL_SENT"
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

# Function to send a message
send_message() {
  local msg="$1"
  local result
  result=$(oc exec -n $TARGET_NAMESPACE $ACTIVE_POD -- bash -c "echo '$msg' | timeout 10 /opt/mqm/samp/bin/amqsput $APPQ $QMname" 2>&1)
  local exit_code=$?
  
  # Check if it's an actual connection error (MQRC 2543 or similar)
  if [ $exit_code -ne 0 ]; then
    if echo "$result" | grep -q "MQRC 2543\|not available\|Connection broken\|MQCONN ended"; then
      # Real connection error - return 2 to show reconnection message
      return 2
    else
      # Other error (timeout, etc.) - return 1 to reconnect silently
      return 1
    fi
  fi
  return 0
}

# Get initial active pod (will login to correct cluster)
CURRENT_CLUSTER=""
ACTIVE_POD=$(get_active_pod)

if [ -z "$ACTIVE_POD" ]; then
  echo "ERROR: No active pod found for $QMInstance in namespace $TARGET_NAMESPACE on either cluster"
  exit 1
fi

echo "========================================="
echo "  MQ Message Persistent Producer"
echo "========================================="
echo "Active cluster: $CURRENT_CLUSTER"
echo "Active pod: $ACTIVE_POD"
echo "Queue Manager: $QMname"
echo "Queue: $APPQ"
echo "Target messages: $MSG_COUNT"
echo "Message delay: ${MSG_DELAY}s"
echo ""
echo "Press Ctrl+C to stop."
echo "NOTE: Will automatically reconnect on CRR failover"
echo "========================================="
echo ""

# Main message sending loop with reconnection
i=1
while $RUNNING && [ $i -le $MSG_COUNT ]; do
  TIMESTAMP=$(date '+%H:%M:%S')
  MSG="Message $i"
  
  # Try to send message
  send_message "$MSG"
  send_result=$?
  
  if [ $send_result -eq 0 ]; then
    TOTAL_SENT=$((TOTAL_SENT + 1))
    echo "[$(date '+%H:%M:%S')] >>> Sent: $MSG"
    i=$((i + 1))
    sleep $MSG_DELAY
  else
    # Message send failed - check if we should show reconnection message
    if [ $send_result -eq 2 ]; then
      # Real connection error - show message
      echo "[$(date '+%H:%M:%S')] ⚠️  Connection lost! Attempting to reconnect..."
    fi
    # For both error types (1 and 2), attempt reconnection
    
    # Wait and try to find new active pod
    sleep $RECONNECT_DELAY
    
    # Get new active pod (will check both clusters)
    NEW_POD=$(get_active_pod)
    
    if [ -n "$NEW_POD" ]; then
      ACTIVE_POD=$NEW_POD
      echo "[$(date '+%H:%M:%S')] ✓ Reconnected to $CURRENT_CLUSTER - pod: $ACTIVE_POD"
      echo "[$(date '+%H:%M:%S')] ↻ Resuming message sending..."
      # Don't increment i - retry the same message
    else
      echo "[$(date '+%H:%M:%S')] ⚠️  No active pod available. Retrying in ${RECONNECT_DELAY}s..."
      sleep $RECONNECT_DELAY
    fi
  fi
done

if $RUNNING; then
  echo ""
  echo "========================================="
  echo "Done. Sent $TOTAL_SENT messages to $QMname/$APPQ."
  echo "========================================="
fi