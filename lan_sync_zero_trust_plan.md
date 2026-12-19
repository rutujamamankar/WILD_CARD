# Offline-First Zero-Trust LAN Sync Engine: Implementation Plan

## Goal Description
Build an enterprise-grade, offline-first **Zero-Trust LAN Data Synchronization Hub** connecting the Central Office Workstation (`server.py` + Web UI) and Ranger Field Handsets (Mobile App). 

In dense tiger reserves like Tadoba-Andhari (TATR), field patrol units operate with zero cellular reception. Surveyors and veterinarians need an offline-first mobile app that holds local models, SQLite databases, and multi-angle reference photos to identify tigers on the spot, verify vaccination records, administer medical interventions, and log field sightings. 

When rangers return to camp or connect to the field station via local Wi-Fi or mobile hotspot:
1. **Cryptographic Device Binding & Exclusive Lock**: Prevents rogue devices on shared hackathon / venue Wi-Fi from tampering with central databases via a one-time 6-digit pairing code and 256-bit token whitelisting.
2. **Staged Incoming Sync Queue (Selective Record Approval)**: Field updates (vaccination toggles, health changes, GPS sightings) are placed into a staging queue where the Chief Officer inspects diffs and selectively approves or rejects them before committing to the master database.
3. **Granular Outgoing Data Scope Policy**: Officer selects what data packets the field handset receives (512-D vectors, multi-angle reference gallery photos, active alerts, sub-range filter).
4. **Interactive Field Handset Simulator**: An embedded handset simulator within the UI for live stage demonstrations without needing a physical phone connected.
5. **Clean, Classic UI**: High-contrast, dark-glass tactical UI matching the Tadoba workstation theme, using Lucide icons (no emojis), seamlessly embedded inside the **Update Master Data** tab (`MasterDataStation.tsx`).

---

## Architecture Overview

```mermaid
graph TD
    subgraph Forest Field (100% Offline)
        A[Ranger Field Handset] -->|Offline Camera Scan| B[Local YOLO Flank Detector]
        B --> C[Local 512-D Re-ID Matching]
        C -->|Match Found: T-11 94.2%| D[Local SQLite DB]
        D -->|Displays Status| E[Vax: NO | Health: INJURED]
        E -->|Ranger Darts & Vaccinates| F[Toggle Vax: YES | Health: HEALTHY]
        F --> G[Pending Sync Queue on Phone]
    end

    subgraph Base Camp LAN / Hotspot Handshake
        G -->|Hotspot / LAN Connect| H[One-Time 6-Digit Pairing Code]
        H --> I[Central Station: Desktop Server]
        I -->|Token Issued: X-Wildcard-Token| J[Exclusive Device Lock Active]
    end

    subgraph Central Office Desktop Workstation
        J -->|Push Field Edits| K[sync_staging_inbox]
        K --> L[Officer Selective Approval UI]
        L -->|Approve & Commit| M[(Master wildcard.db)]
        L -->|Reject Flagged| N[Audit Log / Rejected]
        M -->|Filtered Pull: Vectors + Photos + Alerts| O[Field Handset Local DB]
    end
```

---

## User Review Required

> [!IMPORTANT]
> **No Blind Overwrites**: Field handsets cannot directly overwrite resident records. All incoming vaccination and health changes land in `sync_staging_inbox` and require the Chief Officer to check the box and click **"Approve & Commit Selected"**.

> [!NOTE]
> **Hackathon Isolation**: By generating a 6-digit `PAIRING_CODE` and locking exclusively to the first approved handset (`exclusive_device_lock = True`), any other participant on the venue Wi-Fi who pings `/api/v1/sync/*` will receive `HTTP 403 Forbidden: Unauthorized Device — Exclusive Hackathon Lock Active`.

---

## Proposed Changes

### Component 1: Central Server (`server.py` & `database.py`)

#### [MODIFY] `database.py`
Add schema definitions for `paired_devices` and `sync_staging_inbox`:
```sql
-- Paired Field Handsets (Whitelist & Cryptographic Auth)
CREATE TABLE IF NOT EXISTS paired_devices (
    device_id VARCHAR(64) PRIMARY KEY,
    device_name VARCHAR(128) NOT NULL,
    device_ip VARCHAR(64),
    auth_token VARCHAR(128) NOT NULL,
    is_whitelisted BOOLEAN DEFAULT 1,
    paired_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_sync_at TIMESTAMP
);

-- Staged Incoming Field Data Queue (Zero-Trust Gatekeeper)
CREATE TABLE IF NOT EXISTS sync_staging_inbox (
    staging_id INTEGER PRIMARY KEY AUTOINCREMENT,
    device_id VARCHAR(64) NOT NULL,
    item_type VARCHAR(32) NOT NULL CHECK(item_type IN ('VACCINATION_UPDATE', 'HEALTH_UPDATE', 'FIELD_SIGHTING')),
    tiger_id VARCHAR(32),
    payload_json TEXT NOT NULL,
    status VARCHAR(16) CHECK(status IN ('PENDING', 'APPROVED', 'REJECTED')) DEFAULT 'PENDING',
    received_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    resolved_at TIMESTAMP,
    resolved_by VARCHAR(64),
    FOREIGN KEY (device_id) REFERENCES paired_devices(device_id)
);

CREATE INDEX IF NOT EXISTS idx_staging_status ON sync_staging_inbox(status);
```

#### [MODIFY] `server.py`
1. **Startup Pairing Code & Lock State**:
   - `ACTIVE_PAIRING_CODE = str(secrets.randbelow(900000) + 100000)` (e.g., `849201`).
   - `EXCLUSIVE_DEVICE_LOCK: bool = True`.
2. **Endpoints to Implement**:
   - `GET /api/v1/sync/pairing-status`: Returns the current 6-digit code, lock status, and list of paired devices.
   - `POST /api/v1/sync/pair`: Handshake endpoint. Validates code, generates 256-bit hex token (`secrets.token_hex(32)`), inserts into `paired_devices`, and locks the whitelist.
   - `POST /api/v1/sync/toggle-lock`: Admin endpoint to toggle `exclusive_device_lock` or revoke devices.
   - `POST /api/v1/sync/stage-incoming`: Protected endpoint (`X-Wildcard-Token`). Receives batch of updates and saves them into `sync_staging_inbox`.
   - `GET /api/v1/sync/inbox`: Fetches pending staged updates with enriched tiger comparisons (current DB value vs incoming value).
   - `POST /api/v1/sync/inbox/resolve`: Accepts `{ "approved_ids": [...], "rejected_ids": [...] }`. Commits approved updates directly into `tigers` and `sightings_log` within a database transaction.
   - `POST /api/v1/sync/pull`: Returns filtered master data packet (tigers, 512-D vectors, multi-angle reference photos, active smart alerts) filtered by `range_filter`.

---

### Component 2: Frontend Master Data Station (`MasterDataStation.tsx`)

#### [MODIFY] `MasterDataStation.tsx`
Add a dual-tab architecture:
1. **Tab 1: Master Tiger Catalog & Clinical Roster** (Existing individual tiger demographic, vaccination, and health editor).
2. **Tab 2: Zero-Trust Field Handset LAN Sync Hub**:
   - **Device Access Control Card**: Displays the current 6-digit pairing code, active device lock status, paired handset name/ID, and a "Revoke Device" button.
   - **Incoming Staging Inbox**: Clean, interactive review table displaying all pending updates sent from the field handset:
     - Checkboxes for selecting specific updates.
     - Diff visualization: `T-11 (Mowgli): Vaccinated [NO ➔ YES]`, `Health [INJURED ➔ HEALTHY]`.
     - Action buttons: `[ Approve & Commit Selected ]` and `[ Reject Selected ]`.
   - **Outgoing Data Policy Card**: Interactive toggles for controlling what data field handsets can pull:
     - `[x] Master Biometric Vectors (512-D canonical embeddings)`
     - `[x] Reference Gallery Photos (Left, Right, Frontal angles)`
     - `[x] Active Medical & Poaching Alerts`
     - Territory Scope Dropdown: `All Ranges`, `Moharli`, `Tadoba Core`, `Kolsa`, `Kolara`.
   - **Interactive Field Handset Simulator**:
     - Built-in mobile handset mockup panel enabling the user or presenter to simulate field updates (e.g. darting and marking T-11 vaccinated), push them to the LAN inbox, and watch them appear live on the Chief Officer's workstation for approval.

---

## Mobile Handset App Requirements (For Mobile Teammate)

Provide these exact technical specifications to the teammate building the phone application:

### 1. Local Database Architecture (SQLite / Room / watermelonDB)
The phone app must run completely offline without internet:
- **`tigers` table**: `tiger_id`, `common_name`, `sex`, `is_vaccinated`, `health_status`, `medical_notes`, `primary_avatar`.
- **`biometric_profiles` table**: `profile_id`, `tiger_id`, `flank_side`, `embedding_blob` (512 float32 array).
- **`exemplar_gallery` table**: `tiger_id`, `flank_side` ('LEFT', 'RIGHT', 'FRONTAL'), `local_image_path`.
- **`pending_sync_queue` table**: `queue_id`, `item_type`, `tiger_id`, `payload_json`, `created_at`.

### 2. On-Device AI Inference (TFLite / ONNX Runtime Mobile)
- **Model**: Run `tiger_reid_512d.tflite` or `.onnx` directly on the phone GPU/NPU.
- **Flank Extraction**: Crop the detected tiger flank, run inference to get 512-D vector.
- **Local Matching**: Compute cosine similarity between the live vector and all vectors in the phone's local `biometric_profiles` table.
- **Top Match Display**: Instant identification card showing `T-07 (Choti Tara) - 96.4% Match`.

### 3. Visual Multi-Angle Verification Gallery
- Do not rely solely on the confidence percentage!
- The phone UI must render side-by-side reference images:
  - `[ Live Camera Capture ]` vs `[ Left Flank ]` | `[ Right Flank ]` | `[ Frontal Face ]`
- Allows the field officer to visually verify unique stripe patterns and ear notches before administering vaccines or darting drugs.

### 4. Field Action Controls (Clinical Toggles)
- `[ Mark Vaccinated ]` toggle (changes local DB `is_vaccinated = 1`).
- `[ Update Health Condition ]` selector (`HEALTHY`, `SICK`, `INJURED`).
- `[ Log GPS Field Sighting ]` with auto-detected coordinates and station ID.
- Every action immediately writes to the local SQLite database and queues a record in `pending_sync_queue`.

### 5. Wi-Fi Hotspot LAN Sync Client
- Detects the office PC IP on the Wi-Fi or phone hotspot (e.g. `http://192.168.43.1:8000`).
- Prompts for the 6-digit `PAIRING_CODE` on first setup.
- Receives and stores `auth_token` in `EncryptedSharedPreferences`.
- On "Sync Now":
  - Posts pending queue to `POST /api/v1/sync/stage-incoming` with header `X-Wildcard-Token`.
  - Calls `POST /api/v1/sync/pull` to download newly registered tigers (e.g., T-51) and reference photos into local storage.

---

## High-Value Wildlife Conservation Problems Solved by this Offline Architecture

Present these high-impact points to the judges:

1. **Human-Wildlife Conflict Perimeter Interception**:
   - *Problem*: Cattle-lifters and conflict tigers frequently stray near peripheral villages (Moharli / Kolara fringes).
   - *Solution*: Field patrol officers scanning a tiger near a village perimeter instantly retrieve its full conflict history and territorial aggression profile offline, enabling immediate deployment of non-lethal chili-bomb hazing or darting teams before retaliatory villager poisoning occurs.

2. **Orphan Cub & Displaced Sub-Adult Reunion**:
   - *Problem*: Sub-adult cubs are often found wandering alone in buffer zones. Rangers struggle to determine if the cub is truly orphaned or if its mother is hunting nearby.
   - *Solution*: Instant on-device matching connects the cub to maternal lineage records and recent camera trap sightings in the sub-range, preventing unnecessary captive removal of wild cubs.

3. **Post-Snare Recovery & Wire Snare Wound Tracking**:
   - *Problem*: Poaching snares cause severe wire cuts and limb necrosis. Tigers survive darting removals but require ongoing recovery observation across dense bush.
   - *Solution*: Field vets compare live wounds directly against stored high-resolution forensic case photos from previous interventions to verify tissue regeneration without having to re-tranquilize the animal.

4. **Cryptographic Anti-Poaching Patrol Verification (Zero-Trust Patrol Audit)**:
   - *Problem*: Traditional GPS logs can be spoofed, and rangers often lack verifiable audit trails for patrol presence in remote deep-core compartments.
   - *Solution*: By cryptographically binding sightings to authenticated handsets with immutable timestamps and offline biometric verification, reserve management gains tamper-proof patrol roll-calls.

5. **Carcass & Territorial Fight Forensic Verification**:
   - *Problem*: When a dead tiger is discovered in the core zone, rapid confirmation of identity is vital to rule out poaching versus mortal territorial combat with rival males.
   - *Solution*: Instant stripe matching confirms the deceased individual within seconds, allowing officers to check which resident dominant male took over the territory.

---

## Verification Plan

### Automated Tests
1. **Pairing & Lock Enforcement**:
   - Attempt pairing with incorrect code -> verify `HTTP 400/401`.
   - Attempt pairing with correct code -> verify `HTTP 200` and `auth_token` generation.
   - Attempt pairing a second device while lock is active -> verify `HTTP 403 Forbidden`.
   - Access sync endpoints without token -> verify `HTTP 403 Forbidden`.
2. **Staged Queue & Selective Commit**:
   - Push field updates for `T-11` (vaccination = true, health = HEALTHY) to `/api/v1/sync/stage-incoming`.
   - Verify `tigers` table is UNCHANGED until approval.
   - Call `/api/v1/sync/inbox/resolve` approving the update.
   - Verify `tigers` table is updated with `is_vaccinated = 1` and `health_status = 'HEALTHY'`.
3. **Selective Pull Filtering**:
   - Call `/api/v1/sync/pull` with `range_filter = 'Moharli'` -> verify only Moharli stations and relevant records are returned.

### Manual Verification
1. Open the **Update Master Data** tab (`/settings`).
2. Switch to the **Zero-Trust Field Handset LAN Sync Hub**.
3. Verify the 6-digit pairing code is prominently displayed.
4. Use the built-in Field Handset Simulator to simulate pairing, toggle T-11 vaccination, and push field updates.
5. In the Office Desktop Staging Inbox, inspect the incoming changes with diff badges, select them with checkboxes, and click **Approve & Commit Selected**.
6. Switch to the Master Tiger Catalog and confirm that T-11 now shows as Vaccinated with updated health condition.
