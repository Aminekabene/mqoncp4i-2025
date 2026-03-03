#! /bin/bash
#
# provide needed variables to pass to the switch patch script to switch roles
#
source ../../setup.properties


export HA_DIR_DEPLOY="nativeha-crr/deploy"
export TARGET_NAMESPACE=student1
export QMInstance=student1-mq01ha
export QMpre=mq01
export QMname=mq01ha

# Logon to the active cluster
#oc login https://api.67c20883d1ee7bb0b5beada0.am1.techzone.ibm.com:6443 -u student8 -p welcometoFSMpot
oc login https://api.xxxxxxxxxxxxxxx.ap1.techzone.ibm.com:6443 -u student1 -p welcometopot
oc project student1

( echo "cat <<EOF" ; cat 5-switch-roles-template.yaml ; echo EOF ) | sh > 5-switch-roles.yaml

./scripts/5-switch-patch.sh student1-mq01ha student1
