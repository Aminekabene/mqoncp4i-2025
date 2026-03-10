#! /bin/bash

#Use storage class ibmc-file-gold-gid when running on ROKS clusters
#Use storage class managed-nfs-storage when running on CoC PoT clusters
#mq00 reserved for instructor
export TARGET_NAMESPACE=desjardins-mq1
export QMpre=mq01
export QMInstance=desjardins-mq1-mq01strm
export QMname=mq01strm
export ROUTE=mq01strmchl.chl.mq.ibm.com
export CHLCAPS=MQ01STRMCHL
export CHANNEL=mq01strmchl
export SC=ocs-storagecluster-ceph-rbd
#export SC=ibmc-file-gold-gid
export VERSION=9.4.4.0-r3
export LICENSE=L-CYPF-CRPF3H

( echo "cat <<EOF" ; cat streamq.yaml_template ; echo EOF ) | sh > streamq.yaml

oc apply -f streamq.yaml -n desjardins-mq1

