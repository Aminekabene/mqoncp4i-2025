#!/bin/bash

source ../../setup.properties
#
export HA_DIR_TEST="nativeha-crr/test"
export TARGET_NAMESPACE=student1
export QMInstance=student1-mq01ha
export QMname=mq01ha
export CHLCAPS=MQ01HACHL
export APPQ="APPQ"

./sendMessage-CRR-docker.sh student1 student1-mq01ha mq01ha MQ01HACHL APPQ

# Made with Bob
