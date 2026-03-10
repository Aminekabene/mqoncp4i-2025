#!/bin/bash

# Source setup.properties from the correct location
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$SCRIPT_DIR/../../setup.properties"

export TARGET_NAMESPACE=desjardins-mq1
export QMInstance=desjardins-djdmqha
export QMname=djdmqha
export APPQ=APPQ
export MSG_COUNT=${1:-50}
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

# Function to get active pod
get_active_pod() {
  oc get pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --field-selector=status.phase=Running -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null | grep " true" | head -1 | awk '{print $1}'
}

# Function to send a message
send_message() {
  local msg="$1"
  local result
  result=$(oc exec -n $TARGET_NAMESPACE $ACTIVE_POD -- bash -c "echo '$msg' | /opt/mqm/samp/bin/amqsput $APPQ $QMname" 2>&1)
  return $?
}

# Initial login and setup
if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
  oc login --token=$OCP_CLUSTER1_TOKEN --server=$OCP_CLUSTER1 > /dev/null 2>&1
else
  oc login $OCP_CLUSTER1 -u $OCP_CLUSTER_USER1 -p $OCP_CLUSTER_PASSWORD1 > /dev/null 2>&1
fi
oc project $TARGET_NAMESPACE > /dev/null 2>&1

# Get initial active pod
ACTIVE_POD=$(get_active_pod)

if [ -z "$ACTIVE_POD" ]; then
  echo "ERROR: No active pod found for $QMInstance in namespace $TARGET_NAMESPACE"
  exit 1
fi

echo "========================================="
echo "  MQ Message Persistent Producer"
echo "========================================="
echo "Active pod: $ACTIVE_POD"
echo "Queue Manager: $QMname"
echo "Queue: $APPQ"
echo "Target messages: $MSG_COUNT"
echo "Message delay: ${MSG_DELAY}s"
echo ""
echo "Press Ctrl+C to stop."
echo "========================================="
echo ""

# Main message sending loop with reconnection
i=1
while $RUNNING && [ $i -le $MSG_COUNT ]; do
  TIMESTAMP=$(date '+%H:%M:%S')
  MSG="Message $i"
  
  # Try to send message
  if send_message "$MSG"; then
    TOTAL_SENT=$((TOTAL_SENT + 1))
    echo "[$(date '+%H:%M:%S')] >>> Sent: $MSG"
    i=$((i + 1))
    sleep $MSG_DELAY
  else
    # Message send failed - pod might be down
    echo "[$(date '+%H:%M:%S')] ⚠️  Connection lost! Attempting to reconnect..."
    
    # Wait and try to find new active pod
    sleep $RECONNECT_DELAY
    
    # Re-login and get new active pod
    if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
      oc login --token=$OCP_CLUSTER1_TOKEN --server=$OCP_CLUSTER1 > /dev/null 2>&1
    else
      oc login $OCP_CLUSTER1 -u $OCP_CLUSTER_USER1 -p $OCP_CLUSTER_PASSWORD1 > /dev/null 2>&1
    fi
    oc project $TARGET_NAMESPACE > /dev/null 2>&1
    
    NEW_POD=$(get_active_pod)
    
    if [ -n "$NEW_POD" ]; then
      ACTIVE_POD=$NEW_POD
      echo "[$(date '+%H:%M:%S')] ✓ Reconnected to pod: $ACTIVE_POD"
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