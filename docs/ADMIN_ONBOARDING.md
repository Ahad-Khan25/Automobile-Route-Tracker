# Admin Onboarding & Lifecycle Standard Operating Procedure (SOP)

> **Audience**: Campus Navigator Support & Trust Team  
> **Official Support Verification Inbox**: `raastasupport2026@gmail.com`  
> **Core Rule**: Admins can **never** self-register in the app. Public sign-up (Email or Google) can only ever produce `role = 'user'`. Every university admin is a verified university focal person provisioned out-of-band by our support team.

---

## 1. The 19-Point University Registration & Verification Checklist

Before provisioning any admin account, two support team members (**4-eyes principle**) must verify every required item below:

### A. University (Items 1–5)
| # | Requirement | Why We Need It | Collected Via | Required? |
|---|---|---|---|---|
| 1 | **Full official university name** | Identifies the institution | Request form | **Yes** |
| 2 | **Institution type** (public, private, other) and **recognition reference** (HEC recognition or charter/notification number, or official link) | Confirms it is a real, recognized institution | Request form, verified by support | **Yes** |
| 3 | **Main campus address, city, and province** | Locates the campus and spots duplicates | Request form | **Yes** |
| 4 | **Official website URL** | Lets us cross-check the staff directory and email domain | Request form | **Yes** |
| 5 | **Campus to onboard (name)** and **approximate student count** | Defines the scope of the registration | Request form | Campus: **Yes** · Student count: Optional |

### B. Focal Person (Items 6–9)
| # | Requirement | Why We Need It | Collected Via | Required? |
|---|---|---|---|---|
| 6 | **Full name** | Identity of the admin | Request form | **Yes** |
| 7 | **Designation and department** (e.g. Registrar's Office, IT Director) | Shows they hold a suitable role | Request form | **Yes** |
| 8 | **Official university email** (university domain, not Gmail/Yahoo) | Domain must match the university website | Request form | **Yes** |
| 9 | **Mobile/WhatsApp number** and **official office phone or extension** | Support contact and callback | Mobile in form, office number via support | **Yes** |

### C. Authorization (Items 10–12)
| # | Requirement | Why We Need It | Collected Via | Required? |
|---|---|---|---|---|
| 10 | **Authorization letter on university letterhead**, signed by the Registrar, Director, or Head of Department (must name the focal person and be dated) | Proves the person may act for the university | Emailed to `raastasupport2026@gmail.com` with the request reference | **Yes** |
| 11 | **Name, designation, and official phone of the authorizing officer** | Lets support call back to confirm | Request form | **Yes** |
| 12 | **Proof of employment**: a staff directory link, or the university ID card shown on a short video call (we do not keep a copy) | Confirms the person works there | Support channel | **Yes** (one of the two) |

### D. Agreements (Items 13–15)
| # | Requirement | Why We Need It | Collected Via | Required? |
|---|---|---|---|---|
| 13 | **Accept Terms of Use and Privacy Policy**, and confirm authorization to represent the university | Legal basis for the account | Form checkboxes | **Yes** |
| 14 | **Agree to credential rules**: keep private, change password at first login, use two-step verification, never share account, report loss immediately | Reduces account takeover risk | Form checkbox | **Yes** |
| 15 | **Agree to keep campus information accurate** and notify support when the focal person changes | Keeps access current | Form checkbox | **Yes** |

### E. After Approval / Onboarding (Items 16–19)
| # | Requirement | Why We Need It | Collected Via | Required? |
|---|---|---|---|---|
| 16 | **A backup admin**, verified the same way | Continuity if the focal person leaves | Support channel | Recommended |
| 17 | **Initial campus structure**: building names and sections (Lecture Rooms, Labs, etc.) | Speeds up setup | Admin in app | Optional |
| 18 | **Logo and a short description** | Branding | Admin in app | Optional |
| 19 | **A smartphone with GPS and internet** for on-site location capture | The capture feature needs it | Info only | Heads-up |

---

## 2. Out-of-Band Verification Protocol

1. **Review the Request**:
   ```bash
   dart run tool/list_admins.dart
   ```
2. **Independent Directory & Phone Callback**:
   - Look up the university's main switchboard or Registrar/Director phone number **independently** on the official university website or HEC directory (never rely solely on a phone number pasted in an unverified email).
   - Call the authorizing officer (#11) to confirm they signed the authorization letter (#10) received at `raastasupport2026@gmail.com`.
3. **Two-Person (4-Eyes) Sign-Off**:
   - Operator A performs the document & callback verification and updates `admin_access_requests.notes`.
   - Operator B reviews the verification notes and runs the provisioning CLI.

---

## 3. Provisioning via Support CLI

1. Ensure `.env.support` exists locally (gitignored) with `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and `SUPPORT_OPERATOR`.
2. Run:
   ```bash
   dart run tool/provision_admin.dart \
     --email focal.person@university.edu.pk \
     --name "Dr. Focal Person" \
     --university "FAST-NUCES Islamabad Campus" \
     --uni-id uni-fast-isb \
     --request-id <request-uuid>
   ```
3. Type `PROVISION` when prompted.
4. **Split-Channel Credential Delivery (Mandatory)**:
   - **Channel 1 (Official Email)**: Send an email from `raastasupport2026@gmail.com` to the focal person's official email confirming their account is active and instructing them to open Campus Navigator -> **Sign in** -> **Admin** tab. **Do NOT include the temporary password in the email.**
   - **Channel 2 (Verified Mobile / WhatsApp / Voice Call)**: Send the 20-character temporary password to the verified mobile number (#9). Remind them that temporary credentials expire in **72 hours**.

---

## 4. First-Login Checklist for the Focal Person

1. Open Campus Navigator -> **Sign in** -> select the **Admin** tab.
2. Enter the official university email and the temporary password.
3. The app immediately routes to the **"Set your new password"** screen (`AuthStatus.needsPasswordChange`). All database writes remain blocked (`public.is_admin() = false`) until `complete_password_change()` succeeds.
4. Set a strong new password (at least 10 characters, mixed uppercase/lowercase/digits/symbols, different from the temporary password).
5. If Admin MFA is enabled (`security_settings.require_admin_mfa = true`), scan the TOTP QR code or enter the manual secret in Google Authenticator / Authy and verify the 6-digit code (`aal2`).

---

## 5. Offboarding & Immediate Revocation

When a focal person leaves their role or university authorization is withdrawn:

```bash
dart run tool/revoke_admin.dart --email focal.person@university.edu.pk
```
- Type `REVOKE` to confirm.
- This immediately sets `app_metadata.role = 'user'`, `profiles.role = 'user'`, `profiles.is_active = false`, bans the auth user (`876000h`), and writes an immutable entry to `public.admin_provisioning_log`.
- Because `public.is_admin()` performs a fresh lookup on `public.profiles` on every query, any already-issued JWT loses all admin write privileges **instantly**.

---

## 6. Lost-Credential or Compromised Account Incident Procedure

1. **Immediate Containment**: Run `dart run tool/revoke_admin.dart --email <email>` to freeze all sessions and block writes immediately.
2. **Re-Verification**: Contact the focal person and authorizing officer (#11) via official phone callback to confirm identity.
3. **Password & MFA Reset**:
   - Once re-verified, re-enable and issue a fresh 72-hour temporary password (and optionally clear TOTP MFA factors if the phone was lost):
   ```bash
   dart run tool/reset_admin_password.dart --email focal.person@university.edu.pk --reset-mfa
   ```
4. **Audit Review**: Inspect `public.admin_provisioning_log` and `public.locations` (`captured_by`, `updated_at`) for any unauthorized modifications during the exposure window.
