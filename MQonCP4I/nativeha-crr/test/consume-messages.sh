#!/bin/bash

# Source setup.properties from the correct location
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$SCRIPT_DIR/../../setup.properties"

export TARGET_NAMESPACE=desjardins-mq1
export QMInstance=desjardins-djdmqha
export QMname=djdmqha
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

# Initial login and setup
if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
  oc login --token=$OCP_CLUSTER1_TOKEN --server=$OCP_CLUSTER1 > /dev/null 2>&1
else
  oc login $OCP_CLUSTER1 -u $OCP_CLUSTER_USER1 -p $OCP_CLUSTER_PASSWORD1 > /dev/null 2>&1
fi
oc project $TARGET_NAMESPACE > /dev/null 2>&1

# Function to get active pod
get_active_pod() {
  oc get pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --field-selector=status.phase=Running -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null | grep " true" | head -1 | awk '{print $1}'
}

# Get initial active pod
ACTIVE_POD=$(get_active_pod)

if [ -z "$ACTIVE_POD" ]; then
  echo "ERROR: No active pod found for $QMInstance in namespace $TARGET_NAMESPACE"
  exit 1
fi

echo "========================================="
echo "  MQ Message Stream Consumer (HA-Aware)"
echo "========================================="
echo "Active pod: $ACTIVE_POD"
echo "Queue Manager: $QMname"
echo "Queue: $APPQ"
echo ""
echo "Waiting for messages... Press Ctrl+C to stop."
echo "NOTE: Will automatically reconnect on failover"
echo "========================================="
echo ""

# Continuously watch for and consume messages
while $RUNNING; do
  # Get one message directly - dmpmqmsg will wait if no messages
  TMPFILE="/tmp/mq_msg_$$.txt"
  
  # Use dmpmqmsg to get one message
  OUTPUT=$(oc exec -n $TARGET_NAMESPACE $ACTIVE_POD -- bash -c "dmpmqmsg -m $QMname -I $APPQ -f $TMPFILE -dA -r1 -w 2 >/dev/null 2>&1 && cat $TMPFILE 2>/dev/null && rm -f $TMPFILE" 2>&1)
  
  # Check for pod/connection failures
  if echo "$OUTPUT" | grep -q "error: Internal error\|error: unable to upgrade connection\|container not found\|MQCONN ended with reason code 2059\|MQCONN ended with reason code 2543"; then
    echo "⚠️  Connection lost! Detecting new active pod..."
    
    # Wait a moment for failover to complete
    sleep 3
    
    # Get new active pod
    NEW_POD=$(get_active_pod)
    
    if [ -z "$NEW_POD" ]; then
      echo "⏳ No active pod available yet. Waiting for failover..."
      sleep 5
      continue
    fi
    
    if [ "$NEW_POD" != "$ACTIVE_POD" ]; then
      echo "✅ Failover detected! New active pod: $NEW_POD"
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
