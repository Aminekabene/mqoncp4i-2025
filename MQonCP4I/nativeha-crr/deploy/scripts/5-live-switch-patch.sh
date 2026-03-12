#! /bin/bash
#
# This script will pass the QMgr name for the Live cluster (CLUSTER 1) to switch CRR Role
#
source ../../setup.properties

export QMInstance=$1

# Logon to the active cluster
if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
  oc login --token=$OCP_CLUSTER1_TOKEN --server=$OCP_CLUSTER1 > /dev/null 2>&1
else
  oc login $OCP_CLUSTER1 -u $OCP_CLUSTER_USER1 -p $OCP_CLUSTER_PASSWORD1 > /dev/null 2>&1
fi

oc patch QueueManager $QMInstance --type merge --patch "$(cat 5-switch-roles-cluster1.yaml)"
