#! /bin/bash
##
# This template will get the host for Live cluster to enable the nativeha CRR deploy script
#
source ../../setup.properties

export HA_DIR_DEPLOY="nativeha-crr/deploy"
export TARGET_NAMESPACE=$TARGET_NAMESPACE
export QMInstance=$QMInstance
export QMpre=$QMpre
export QMname=$QMname

# Logon to the recovery cluster to get route information
echo "Logging into Cluster 2 to get recovery route to patch live QMgr"
# Use token-based authentication if available, otherwise fall back to username/password
if [ ! -z "$OCP_CLUSTER2_TOKEN" ]; then
  oc login --token=$OCP_CLUSTER2_TOKEN --server=$OCP_CLUSTER2
else
  oc login $OCP_CLUSTER2 -u $OCP_CLUSTER_USER2 -p $OCP_CLUSTER_PASSWORD2
fi
oc project $TARGET_NAMESPACE

( echo "cat <<EOF" ; cat 3-live-enable-crr-template.yaml ; echo EOF ) | sh > 3-live-enable-crr.yaml

./scripts/3-live-enable-patch.sh $QMInstance
