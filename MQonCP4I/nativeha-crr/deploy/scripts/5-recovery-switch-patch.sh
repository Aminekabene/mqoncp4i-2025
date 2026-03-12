#! /bin/bash
#
# This script will pass the QMgr name for the recovery cluster (CLUSTER 2) to switch CRR Role
#
source ../../setup.properties

export QMInstance=$1

# Logon to the active cluster
if [ ! -z "$OCP_CLUSTER2_TOKEN" ]; then
  oc login --token=$OCP_CLUSTER2_TOKEN --server=$OCP_CLUSTER2 > /dev/null 2>&1
else
  oc login $OCP_CLUSTER2 -u $OCP_CLUSTER_USER2 -p $OCP_CLUSTER_PASSWORD2 > /dev/null 2>&1
fi

oc patch QueueManager $QMInstance --type merge --patch "$(cat 5-switch-roles-cluster2.yaml)"
