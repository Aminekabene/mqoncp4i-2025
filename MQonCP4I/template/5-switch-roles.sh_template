#! /bin/bash
#
# provide needed variables to pass to the switch patch script to switch roles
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
  oc login --token=${OCP_CLUSTER1_TOKEN} --server=${OCP_CLUSTER1}
else
  oc login ${OCP_CLUSTER1} -u ${OCP_CLUSTER_USER1} -p ${OCP_CLUSTER_PASSWORD1}
fi
oc project $TARGET_NAMESPACE

( echo "cat <<EOF" ; cat 5-switch-roles-template.yaml ; echo EOF ) | sh > 5-switch-roles.yaml

./scripts/5-switch-patch.sh $QMInstance $TARGET_NAMESPACE
