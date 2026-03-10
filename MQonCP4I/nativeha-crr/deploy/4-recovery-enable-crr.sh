#! /bin/bash
#
# This template will get the host for Live cluster to enable the nativeha CRR deploy script
#
source ../../setup.properties

export HA_DIR_DEPLOY="nativeha-crr/deploy"
export TARGET_NAMESPACE=desjardins-mq1
export QMInstance=desjardins-mq1-mq01ha
export QMpre=mq01
export QMname=mq01ha

# Logon to the active cluster
# Use token-based authentication if available, otherwise fall back to username/password
if [ ! -z "" ]; then
  oc login --token= --server=https://api.xxxxxxxxxxxxxxx.ap1.techzone.ibm.com:6443
else
  oc login https://api.xxxxxxxxxxxxxxx.ap1.techzone.ibm.com:6443 -u desjardins-mq1 -p welcometopot
fi
oc project desjardins-mq1

( echo "cat <<EOF" ; cat 4-recovery-enable-crr-template.yaml ; echo EOF ) | sh > 4-recovery-enable-crr.yaml

./scripts/4-recovery-enable-patch.sh desjardins-mq1-mq01ha

