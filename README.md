# Secure Sphere

Secure Sphere is an all-in-one cybersecurity toolkit built with Flutter. It brings together everyday privacy, encryption, scanning, and network diagnostic tools in a single mobile app so you don't have to install a dozen separate utilities.

## What's Inside

### Vault & Storage
- **Password Vault:** Save app logins and passwords locally. Everything is encrypted with a Master PIN using AES-GCM and BCrypt hashing, with brute-force lockout protection.
- **Secure Notes:** Store private notes encrypted with your Master PIN. Includes search and a 3-minute auto-lock timer.
- **Contacts Secure Storage:** Keep encrypted contact records alongside RSA key pairs.

### Encryption & Privacy Tools
- **Text Encryption:** Encrypt and decrypt messages using AES (password), RSA (public/private key pairs), or Hybrid encryption.
- **RSA Key Manager:** Generate 2048-bit RSA key pairs on your device and save public/private keys for your contacts.
- **Steganography:** Hide secret text inside normal images and read hidden messages back out. *(Tip: share encoded images as documents/files so messaging apps don't compress and strip the hidden data.)*
- **EXIF Metadata Tool:** Inspect hidden metadata (like GPS coordinates and camera info) inside photos and strip it clean before sharing.
- **Crypto Home:** A single dashboard hub for all encryption tools (text encryption, RSA keys, steganography, file hashing).

### Scanners & Threat Checks
- **QR & Barcode Scanner:** Scan QR codes from your camera or gallery. Automatically checks URLs for malware/phishing, parses Wi-Fi credentials, and flags suspicious keywords in UPI payment codes.
- **URL Scanner & Expander:** Check links against Google Safe Browsing and VirusTotal, or unshorten links (like bit.ly) to see the full redirect chain before opening them.
- **Email & Password Breach Check:** Check if your email or password has shown up in known data breaches (uses k-anonymity so your actual password is never sent over the network).
- **File Hash & Malware Check:** Generate a file's SHA-256 hash and check it against VirusTotal.
- **Hash Generator & Matcher:** Generate MD5, SHA-1, SHA-224, SHA-256, SHA-384, and SHA-512 hashes or verify text against an existing hash.

### Network & Web Security
- **Website Security & Header Analyzer:** Audit a domain's TLS configuration and inspect HTTP security headers (HSTS, CSP, X-Frame-Options, etc.).
- **SSL Checker:** View a site's SSL/TLS certificate details, issuer, and expiration countdown.
- **IP Reputation & Location:** Look up abuse confidence scores, ISP info, and geolocation for any IP address.
- **CVE Details:** Look up Common Vulnerabilities and Exposures by ID, including CVSS scores and references.
- **Port Scanner:** Scan common ports or a custom range on a host to see what's open.
- **VPN Leak Check:** Check if your VPN tunnel is active and test for public IP or DNS leaks.

### Device & Developer Utilities
- **Device Security & Info:** Check root/jailbreak status, developer mode, hardware specs, storage space, and advertising ID.
- **JWT Decoder:** Decode JSON Web Token headers and payloads offline and check token expiration.
- **Account & App Lock:** Local account setup with email OTP verification, password reset, profile avatar cropping, and fingerprint/biometric login.

## Getting Started

### Prerequisites
- Flutter SDK (Dart `^3.13.5`)
- Android Studio / VS Code with Android or iOS build tools

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/masoodulhassanai-coder/Secure-Sphere.git
   cd Secure-Sphere
