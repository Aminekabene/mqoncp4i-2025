#! /bin/bash
#
# This template will get the host for Live cluster to enable the nativeha CRR deploy script
#
source ../../setup.properties

export HA_DIR_DEPLOY="nativeha-crr/deploy"
export TARGET_NAMESPACE=$TARGET_NAMESPACE
export QMInstance=$QMInstance
export QMpre=$QMpre
export QMname=$QMname

# Logon to the active cluster
# Use token-based authentication if available, otherwise fall back to username/password
if [ ! -z "$OCP_CLUSTER1_TOKEN" ]; then
  oc login --token=$OCP_CLUSTER1_TOKEN --server=$OCP_CLUSTER1
else
  oc login $OCP_CLUSTER1 -u $OCP_CLUSTER_USER1 -p $OCP_CLUSTER_PASSWORD1
fi
oc project $TARGET_NAMESPACE

( echo "cat <<EOF" ; cat 4-recovery-enable-crr-template.yaml ; echo EOF ) | sh > 4-recovery-enable-crr.yaml

./scripts/4-recovery-enable-patch.sh $QMInstance

