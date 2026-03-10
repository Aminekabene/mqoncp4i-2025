# Cross Region Recovery (CRR) Setup Guide for Desjardins MQ

## Overview

This guide provides step-by-step instructions for setting up IBM MQ Native HA with Cross Region Replication (CRR) for the Desjardins environment.

## Environment Details

- **Namespace**: `desjardins-mq1`
- **Queue Manager Name**: `mq01ha`
- **Student Number**: `01`
- **Cluster 1 (Live)**: `https://api.699871f7da1a5630ac83905f.am1.techzone.ibm.com:6443`
- **Cluster 2 (Recovery)**: `https://api.699df466a30fe8f1413bc4a2.am1.techzone.ibm.com:6443`
- **Storage Class**: `ocs-storagecluster-ceph-rbd`

## Prerequisites

✅ Lab 1a completed (Live Queue Manager deployed on Cluster 1)
✅ Access to both OpenShift clusters with tokens
✅ All deployment scripts generated successfully

## Setup Steps

### Step 1: Deploy Recovery Queue Manager on Cluster 2

Navigate to the deployment directory and run the recovery deployment script:

```bash
cd /Users/aminekabene/Documents/GitHub/mqoncp4i-2025/MQonCP4I/nativeha-crr/deploy
./2-recovery-deploy.sh
```

**What this does:**

- Logs into Cluster 2 using token authentication
- Creates the recovery Queue Manager with 3 replicas
- Configures TLS certificates for secure communication
- Creates the necessary Kubernetes resources (QueueManager, Secrets, Routes)

**Expected Output:**

- Queue Manager pods created: `desjardins-mq1-mq01ha-ibm-mq-0`, `desjardins-mq1-mq01ha-ibm-mq-1`, `desjardins-mq1-mq01ha-ibm-mq-2`
- Status should show as "Recovery group leader"

**Verification:**

```bash
# Login to Cluster 2
oc login --token=sha256~L3P-CikTqU4NQT04k0bKa8kqhAuR0InfzxGWz0UuZn4 --server=https://api.699df466a30fe8f1413bc4a2.am1.techzone.ibm.com:6443

# Check pods
oc get pods -n desjardins-mq1

# Check Queue Manager status (from pod terminal)
oc rsh desjardins-mq1-mq01ha-ibm-mq-0 dspmq
```

---

### Step 2: Enable CRR on Live Queue Manager (Cluster 1)

Run the script to enable CRR on your live cluster:

```bash
cd /Users/aminekabene/Documents/GitHub/mqoncp4i-2025/MQonCP4I/nativeha-crr/deploy
./3-live-enable-crr.sh
```

**What this does:**

- Logs into Cluster 2 to get the recovery route hostname
- Patches the Live Queue Manager on Cluster 1 with CRR configuration
- Establishes the connection between Live and Recovery clusters

**Expected Output:**

- Script retrieves the recovery cluster route
- Patches applied successfully to Live Queue Manager

---

### Step 3: Enable CRR on Recovery Queue Manager (Cluster 2)

Run the script to enable CRR on your recovery cluster:

```bash
cd /Users/aminekabene/Documents/GitHub/mqoncp4i-2025/MQonCP4I/nativeha-crr/deploy
./4-recovery-enable-crr.sh
```

**What this does:**

- Logs into Cluster 1 to get the live route hostname
- Patches the Recovery Queue Manager on Cluster 2 with CRR configuration
- Completes the bidirectional connection setup

**Expected Output:**

- Script retrieves the live cluster route
- Patches applied successfully to Recovery Queue Manager

---

### Step 4: Verify CRR Connection

Check that both Queue Managers are properly connected:

**On Cluster 1 (Live):**

```bash
oc login --token=sha256~hLdo5-gQyVpbfKzQZSN1ospZH3O1MV993J6eTtfeA5k --server=https://api.699871f7da1a5630ac83905f.am1.techzone.ibm.com:6443
oc project desjardins-mq1
oc rsh desjardins-mq1-mq01ha-ibm-mq-0 dspmq -o nativeha -g
```

**Expected Output:**

```
QMNAME(mq01ha)    ROLE(Live) INSTANCE(inst1) INSYNC(Yes) QUORUM(3/3)
```

**On Cluster 2 (Recovery):**

```bash
oc login --token=sha256~L3P-CikTqU4NQT04k0bKa8kqhAuR0InfzxGWz0UuZn4 --server=https://api.699df466a30fe8f1413bc4a2.am1.techzone.ibm.com:6443
oc project desjardins-mq1
oc rsh desjardins-mq1-mq01ha-ibm-mq-0 dspmq -o nativeha -g
```

**Expected Output:**

```
QMNAME(mq01ha)    ROLE(Recovery) INSTANCE(inst1) INSYNC(Yes) QUORUM(3/3)
```

---

### Step 5: Test Message Flow with CRR

Open **two separate terminal windows** for testing:

**Terminal 1 - Start Message Sender:**

```bash
cd /Users/aminekabene/Documents/GitHub/mqoncp4i-2025/MQonCP4I/nativeha-crr/test
./sendMessage-CRR-setup.sh
```

**Terminal 2 - Start Message Consumer:**

```bash
cd /Users/aminekabene/Documents/GitHub/mqoncp4i-2025/MQonCP4I/nativeha-crr/test
./getMessage-CRR-setup.sh
```

**What this does:**

- Generates CCDT (Client Channel Definition Table) with both cluster routes
- Sends/receives messages using automatic failover between clusters
- Messages are replicated across regions

---

### Step 6: Check Current Roles

Before performing a failover, check the current role of each cluster:

```bash
cd /Users/aminekabene/Documents/GitHub/mqoncp4i-2025/MQonCP4I/nativeha-crr/deploy
./6-get-roles.sh
```

**Expected Output:**

```
Cluster 1 - Role is: Live
Cluster 2 - Role is: Recovery
```

---

### Step 7: Perform Controlled Failover (Switch Roles)

Test the failover capability by switching roles between clusters:

```bash
cd /Users/aminekabene/Documents/GitHub/mqoncp4i-2025/MQonCP4I/nativeha-crr/deploy
./5-switch-roles.sh
```

**What this does:**

- Checks current role of each cluster
- Patches both Queue Managers to switch roles
- Cluster 1 becomes Recovery
- Cluster 2 becomes Live
- Queue Manager pods restart to apply changes

**Expected Behavior:**

- The send/receive applications will disconnect briefly
- Applications automatically reconnect to the new Live cluster
- Messages continue to flow without data loss

**Verification:**

```bash
./6-get-roles.sh
```

**Expected Output (after switch):**

```
Cluster 1 - Role is: Recovery
Cluster 2 - Role is: Live
```

---

## Monitoring and Troubleshooting

### View Detailed Native HA Status

**From any Queue Manager pod:**

```bash
oc rsh desjardins-mq1-mq01ha-ibm-mq-0 dspmq -o nativeha -x -m mq01ha
```

**Expected Output:**

```
QMNAME(mq01ha)    ROLE(Live) INSTANCE(inst1) INSYNC(Yes) QUORUM(3/3)
    INSTANCE(mq01ha-ibm-mq-0) ROLE(Active)  REPLADDR(mq01ha-ibm-mq-0) CONNACTV(Yes) INSYNC(Yes) BACKLOG(0) CONNINST(Yes)
    INSTANCE(mq01ha-ibm-mq-1) ROLE(Replica) REPLADDR(mq01ha-ibm-mq-1) CONNACTV(Yes) INSYNC(Yes) BACKLOG(0) CONNINST(Yes)
    INSTANCE(mq01ha-ibm-mq-2) ROLE(Replica) REPLADDR(mq01ha-ibm-mq-2) CONNACTV(Yes) INSYNC(Yes) BACKLOG(0) CONNINST(Yes)
```

### Check Queue Manager Logs

```bash
oc logs desjardins-mq1-mq01ha-ibm-mq-0 -n desjardins-mq1
```

### Check Pod Status

```bash
oc get pods -n desjardins-mq1 -w
```

### Common Issues and Solutions

**Issue: Pods not starting**

- Check storage class availability: `oc get sc`
- Verify PVC creation: `oc get pvc -n desjardins-mq1`

**Issue: CRR not connecting**

- Verify routes are accessible: `oc get routes -n desjardins-mq1`
- Check network connectivity between clusters
- Verify TLS certificates are properly configured

**Issue: Messages not replicating**

- Check INSYNC status: `dspmq -o nativeha -g`
- Verify BACKLOG is low (< 100)
- Check both clusters are in QUORUM

---

## Key Files and Locations

### Deployment Scripts

- `1-live-deploy.sh` - Deploy Live Queue Manager (Lab 1a)
- `2-recovery-deploy.sh` - Deploy Recovery Queue Manager
- `3-live-enable-crr.sh` - Enable CRR on Live cluster
- `4-recovery-enable-crr.sh` - Enable CRR on Recovery cluster
- `5-switch-roles.sh` - Switch roles between clusters
- `6-get-roles.sh` - Check current roles

### Test Scripts

- `sendMessage-CRR-setup.sh` - Send messages with CRR
- `getMessage-CRR-setup.sh` - Receive messages with CRR

### Configuration Files

- `setup.properties` - Main configuration file
- `nativeha-crr/deploy/certs/` - TLS certificates
- `nativeha-crr/test/ccdt_generated.json` - Client connection definitions

---

## Architecture Overview

```
┌─────────────────────────────────────┐
│         Cluster 1 (Live)            │
│  ┌─────────────────────────────┐   │
│  │   mq01ha-ibm-mq-0 (Active)  │   │
│  │   mq01ha-ibm-mq-1 (Replica) │   │◄──── Replication ────►
│  │   mq01ha-ibm-mq-2 (Replica) │   │
│  └─────────────────────────────┘   │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│       Cluster 2 (Recovery)          │
│  ┌─────────────────────────────┐   │
│  │   mq01ha-ibm-mq-0 (Active)  │   │
│  │   mq01ha-ibm-mq-1 (Replica) │   │
│  │   mq01ha-ibm-mq-2 (Replica) │   │
│  └─────────────────────────────┘   │
└─────────────────────────────────────┘
```

---

## Next Steps

After completing this lab, you can:

1. Test automatic failover scenarios
2. Monitor replication lag and performance
3. Practice disaster recovery procedures
4. Explore advanced MQ configurations

---

## Support and Resources

- IBM MQ Documentation: https://www.ibm.com/docs/en/ibm-mq
- Cloud Pak for Integration: https://www.ibm.com/docs/en/cloud-paks/cp-integration
- Native HA Guide: https://www.ibm.com/docs/en/ibm-mq/9.4?topic=manager-native-ha

---

**Setup completed successfully! ✅**

Your Cross Region Recovery environment is now ready for testing and demonstration.
