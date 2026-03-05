#!/bin/bash

# Source setup.properties from Desktop
source ~/Desktop/setup.properties

export TARGET_NAMESPACE=desjardins-mq1
export QMInstance=desjardins-djdmqha
export QMname=djdmqha
export APPQ=APPQ

# Flag for clean exit
RUNNING=true
TOTAL_RECEIVED=0

# Cleanup function
cleanup() {
  RUNNING=false
  echo ""
  echo "========================================="
  echo "Monitor stopped."
  echo "Total messages detected: $TOTAL_RECEIVED"
  echo "========================================="
  exit 0
}
trap cleanup SIGINT SIGTERM

oc login $OCP_CLUSTER1 --token=$OCP_TOKEN1 > /dev/null 2>&1
oc project $TARGET_NAMESPACE > /dev/null 2>&1

# Get the active pod (1/1 Running)
ACTIVE_POD=$(oc get pods -n $TARGET_NAMESPACE -l app.kubernetes.io/instance=$QMInstance --field-selector=status.phase=Running -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null | grep " true" | head -1 | awk '{print $1}')

if [ -z "$ACTIVE_POD" ]; then
  echo "ERROR: No active pod found for $QMInstance in namespace $TARGET_NAMESPACE"
  exit 1
fi

echo "========================================="
echo "  MQ Queue Monitor (Live)"
echo "========================================="
echo "Active pod: $ACTIVE_POD"
echo "Queue Manager: $QMname"
echo "Queue: $APPQ"
echo ""
echo "Monitoring queue activity... Press Ctrl+C to stop."
echo "========================================="
echo ""

# Function to get queue depth
get_depth() {
  oc exec -n $TARGET_NAMESPACE $ACTIVE_POD -- bash -c "echo 'DISPLAY QLOCAL($APPQ) CURDEPTH' | runmqsc $QMname" 2>/dev/null | grep "CURDEPTH(" | sed 's/.*CURDEPTH(\([0-9]*\)).*/\1/' | tr -d ' '
}

# Get initial depth
LAST_DEPTH=$(get_depth)
if [ -z "$LAST_DEPTH" ]; then
  LAST_DEPTH=0
fi

echo "[$(date '+%H:%M:%S')] Initial queue depth: $LAST_DEPTH"
echo ""

# Continuously monitor queue
while $RUNNING; do
  # Get current queue depth
  CURRENT_DEPTH=$(get_depth)
  
  # Skip if no depth returned
  if [ -z "$CURRENT_DEPTH" ]; then
    sleep 1
    continue
  fi
  
  # Check for changes
  if [ "$CURRENT_DEPTH" != "$LAST_DEPTH" ]; then
    DIFF=$((CURRENT_DEPTH - LAST_DEPTH))
    
    if [ "$DIFF" -gt 0 ]; then
      # Messages added
      echo "[$(date '+%H:%M:%S')] 📨 +$DIFF message(s) ADDED → Queue depth now: $CURRENT_DEPTH"
      TOTAL_RECEIVED=$((TOTAL_RECEIVED + DIFF))
    else
      # Messages removed
      REMOVED=$((-DIFF))
      echo "[$(date '+%H:%M:%S')] 📤 -$REMOVED message(s) REMOVED → Queue depth now: $CURRENT_DEPTH"
    fi
    
    LAST_DEPTH=$CURRENT_DEPTH
  fi
  
  sleep 1
done

# Made with Bob
