#! /bin/bash
##
# This template will get the host for Live cluster to enable the nativeha CRR deploy script
#
source ../../setup.properties

export HA_DIR_DEPLOY="nativeha-crr/deploy"
export TARGET_NAMESPACE=desjardins-mq1
export QMInstance=desjardins-mq1-mq01ha
export QMpre=mq01
export QMname=mq01ha

# Logon to the recovery cluster to get route information
echo "Logging into Cluster 2 to get recovery route to patch live QMgr"
# Use token-based authentication if available, otherwise fall back to username/password
if [ ! -z "" ]; then
  oc login --token= --server=https://api.yyyyyyyyyyyyyyy.ap1.techzone.ibm.com:6443
else
  oc login https://api.yyyyyyyyyyyyyyy.ap1.techzone.ibm.com:6443 -u desjardins-mq1 -p welcometopot
fi
oc project desjardins-mq1

( echo "cat <<EOF" ; cat 3-live-enable-crr-template.yaml ; echo EOF ) | sh > 3-live-enable-crr.yaml

./scripts/3-live-enable-patch.sh desjardins-mq1-mq01ha
