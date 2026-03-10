#!/bin/bash

source ../../setup.properties
#
export HA_DIR_TEST="nativeha-crr/test"
export TARGET_NAMESPACE=desjardins-mq1
export QMInstance=desjardins-mq1-mq01ha
export QMname=mq01ha
export CHLCAPS=MQ01HACHL
export APPQ="APPQ"

./sendMessage-CRR.sh desjardins-mq1 desjardins-mq1-mq01ha mq01ha MQ01HACHL APPQ
