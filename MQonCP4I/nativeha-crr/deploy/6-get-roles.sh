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

./scripts/6-current-roles.sh student1-mq01ha student1
