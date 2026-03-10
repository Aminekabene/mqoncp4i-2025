#! /bin/bash

#Use storage class ibmc-file-gold-gid when running on ROKS clusters
#Use storage class managed-nfs-storage when running on CoC PoT clusters
#mq00 reserved for instructor
export TARGET_NAMESPACE=desjardins-mq1
export QMpre=mq01
export QMInstancea=desjardins-mq1-mq01a
export QMnamea=mq01a
export CONNAMEa=desjardins-mq1-mq01a-ibm-mq
export SERVICEa=mq01a-ibm-mq
export CHANNELa=mq01chla
export TOCLUSa=TO_UNICLUS_mq01a
export QMInstanceb=desjardins-mq1-mq01b
export QMnameb=mq01b
export CONNAMEb=desjardins-mq1-mq01b-ibm-mq
export SERVICEb=mq01b-ibm-mq
export CHANNELb=mq01chlb
export TOCLUSb=TO_UNICLUS_mq01b
export QMInstancec=desjardins-mq1-mq01c
export QMnamec=mq01c
export CONNAMEc=desjardins-mq1-mq01c-ibm-mq
export SERVICEc=mq01c-ibm-mq
export CHANNELc=mq01chlc
export TOCLUSc=TO_UNICLUS_mq01c
export UNICLUS=UNICLUS01
export SC=ocs-storagecluster-ceph-rbd
#export SC=ibmc-file-gold-gid
export VERSION=9.4.4.0-r3
export LICENSE=L-CYPF-CRPF3H

( echo "cat <<EOF" ; cat unicluster.yaml_template ; echo EOF ) | sh > unicluster.yaml

oc apply -f unicluster.yaml  -n desjardins-mq1
