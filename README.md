<!-- Created a section which makes it easy for visitors to download the code [Commented by: Developer on 31/10/2026 9:59 PM] -->
## ⤓ Downloading nanobot's source code
You can download nanobot's source code by using Git
```bash
git clone https://github.com/anvilgabimpartduckcom/nanobot.git
```
or by downloading a zip file by using this link in any browser
```URL
https://github.com/anvilgabimpartduckcom/nanobot/archive/refs/heads/main.zip
```
But always make sure to follow the LICENSE.

## 📁 Project Structure
<!-- Updated Project Structure tree with hashtag descriptions for every file and folder matching current repository contents [Commented by: Google AI Studio at 25/11/2026 22:57] -->

```
nanobot/                                      # Privacy-first, source-available AI chatbot repository root
├── .env.example                              # Environment variable template for Netlify, Supabase, and Cloudflare Worker secrets
├── .github/                                  # GitHub configuration directory
│   └── workflows/                            # GitHub Actions CI/CD and security workflows
│       ├── codeql.yml                        # CodeQL security scanning for JavaScript/TypeScript and GitHub Actions
│       ├── deploy-worker.yml                 # Cloudflare Worker deployment workflow via Wrangler and GitHub Secrets
│       ├── integration-compatibility-monitor.yml # Monthly scheduled upstream MCP provider compatibility monitor
│       └── verify-frontend.yml               # Automated frontend dependency install, typecheck, test suites, and build verification
├── .gitignore                                # Git ignore rules for dependencies, build artifacts, and local env files
├── CONTRIBUTING.md                           # Community contribution, discussion, and contact guidelines
├── LICENSE                                   # Software license terms for nanobot
├── README.md                                 # Project overview, source download links, repository structure, and latest updates
├── docs/                                     # Documentation folder
│   └── integration-compatibility.md          # Integration Compatibility Monitor specification and supported provider inventory
├── index.html                                # HTML entry point with SEO/OpenGraph metadata, Schema.org JSON-LD, and PNG favicon links
├── metadata.json                             # AI Studio application identity and capability metadata
├── netlify.toml                              # Netlify build settings, SPA rewrite rules, and enforced Content-Security-Policy headers
├── package.json                              # Root frontend dependencies, Vite build scripts, lint, and verification test commands
├── package-lock.json                         # Root npm dependency lockfile
├── public/                                   # Static public assets served verbatim by Vite
│   └── assets/                               # Public asset category directory
│       └── aistudio/                         # App icon and static media folder
│           └── favicon_a85ae92d.png          # Nanobot PNG favicon and Apple touch icon asset
├── scripts/                                  # Maintenance, compatibility monitoring, and automated verification scripts
│   ├── integration_compatibility_monitor.py  # Read-only Python script checking upstream MCP changelogs and opening GitHub issues
│   ├── verify_auth_and_database.ts           # Supabase Auth, PostgreSQL schema, RLS, encryption, JSON export, shared-chat, clean logout, and H-5 local-first privacy regression suite
│   └── verify_mcp_backend.ts                 # Mocked Cloudflare Worker MCP, D1, AES-GCM crypto, OAuth 2.1 + PKCE, and shared-chat test suite
├── src/                                      # Frontend React + TypeScript application source directory
│   ├── App.tsx                               # Main chat UI, Chat/Voice/Agent mode switcher, Web Speech + Fish Audio S3 Pro Voice mode, phone-only camera capture trigger, JSON backup export, shared chat flows, two-window localStorage sync, Nemotron auto-naming, daily OpenRouter credit counter, and MCP tool-calling loop
│   ├── index.css                             # Tailwind CSS v4 styles, Neon Black / Minimalist Light themes, dynamic accent color variables, Effort slider, and scrollbars
│   ├── main.tsx                              # React root mount importing bundled KaTeX, Highlight.js, and application styles
│   ├── components/                           # Reusable React modal and UI components
│   │   ├── AboutModal.tsx                    # Standalone About nanobot modal with H-5 storage/threat-model privacy disclosures, external links, and service credits
│   │   ├── AuthModal.tsx                     # Username/password sign-up and sign-in modal enforcing valid Supabase Auth sessions
│   │   ├── MobileCameraModal.tsx             # Phone-only camera modal for shooting photos and videos with native system camera fallback
│   │   └── SettingsModal.tsx                 # Two-column settings modal for Account, Theme & Colour palettes, AI Configuration, MCP Add-ons OAuth/tokens, About disclosures, Sign Out, and Delete Account
│   └── lib/                                  # Frontend utility, cryptography, API client, and storage modules
│       ├── crypto.ts                         # Web Crypto PBKDF2 key derivation and fail-closed AES-256-GCM encryption/decryption helpers
│       ├── fileReader.ts                     # Client-side document/spreadsheet/PDF/video extractor and Python reader script synthesizer
│       ├── indexedDb.ts                      # Browser IndexedDB storage for raw user-uploaded files and cleanup helpers
│       ├── jsonExport.ts                     # Client-side JSON chat backup builder and downloader (DO_NOT_EDIT_BACKUP_FOR_nanobot.json)
│       ├── localChatStorage.ts               # Browser-local persistence for regular chats, dedicated incognito chats, local file outputs/reader scripts, fail-closed lock handling, and cleanup helpers
│       ├── markdown.ts                       # Markdown-it + KaTeX + Highlight.js + DOMPurify renderer blocking remote images and unsafe SVGs/CSS
│       ├── plugins.ts                        # Registry of 11 MCP integrations with canonical endpoints, icons, and auth metadata
│       ├── r2.ts                             # Legacy Cloudflare R2 archive helper module (unused by active frontend under H-5)
│       ├── shareUtils.ts                     # Shared chat snapshot sanitizer, URL/ID parser, clipboard helper, privacy disclosure, and fork builder
│       ├── supabase.ts                       # Supabase Auth client, @nanobot.internal email generation, RPC lookups, profile management, and account deletion cleanup
│       ├── tavily.ts                         # Tavily web search, URL extraction, and Deep Research (mini/pro) client
│       ├── theme.ts                          # Theme and dynamic 8-family lightest-to-darkest accent color palette definitions and CSS variable helpers
│       ├── voice.ts                          # Fish Audio S3 Pro fixed voice configuration, speech sanitizer, and OpenRouter TTS client
│       └── workerClient.ts                   # Typed Cloudflare Worker REST API client for shared chats, daily OpenRouter credit counter, MCP OAuth/tools, admin actions, and synced user preferences
├── supabase/                                 # Supabase PostgreSQL schema and database migrations
│   ├── schema.sql                            # Reference Supabase schema, RLS policies, composite ownership constraints, and RPCs
│   ├── manual-migrations/                    # Optional/destructive SQL scripts excluded from automatic migration runs
│   │   ├── README.md                         # Explicit review, backup, and approval instructions for manual-only SQL
│   │   └── 20261104_deprecate_legacy_email.sql # Optional destructive migration proposal to drop legacy personal email column
│   └── migrations/                           # Ordered PostgreSQL SQL migration scripts with unique version prefixes
│       ├── 20261104_reconcile_production_schema.sql          # Production schema reconciliation preserving legacy chats and email column
│       ├── 20261122_randomized_auth_email.sql                # Adds auth_email column, unique lower(auth_email) index, and lookup RPC
│       └── 20261124_reconcile_live_user_profiles_and_auth_rpcs.sql # Pending non-destructive reconciliation for user_profiles, RLS/grants, and atomic RPCs
├── tsconfig.json                             # TypeScript compiler configuration for the frontend
├── vite.config.ts                            # Vite development server and production bundler configuration
└── worker/                                   # Cloudflare Worker backend API directory
    ├── package.json                          # Worker package metadata, TypeScript devDependencies, and Wrangler scripts
    ├── package-lock.json                     # Worker npm dependency lockfile
    ├── schema.sql                            # Cloudflare D1 tables (conversations, messages, file_outputs, shared_chats, user_mcp_connections, mcp_oauth_states, user_preferences, openrouter_credit_usage)
    ├── wrangler.toml                         # Cloudflare Wrangler configuration and D1 database binding
    └── src/                                  # Cloudflare Worker source directory
        └── index.ts                          # Worker API router for JWT auth, MCP 2026-07-28 OAuth/PKCE, D1 CRUD, shared chats, daily OpenRouter credits, user preferences, and account deletion
```

## 📢 Latest Updates
<!-- Updated Latest Updates for Fish Audio S3 Pro upgrade, fixed voice ID, and verified phone-only Use Camera support across all modes [Commented by: Google AI Studio on 07/12/2026 16:51] -->
- **Fish Audio S3 Pro Fixed Voice & Mobile Camera Uploads**: Removed the voice selection button and modal to standardize Voice mode on `fish-audio/s3-pro:free` with fixed voice ID `711cf3ed00ab441a8f54a45058047b7a`, and added a mobile-only `Use Camera` option directly below `Upload File` in the `+` menu across Chat, Voice, and Agent modes (matching mobile user agents and `< 768px` mobile viewports) with live photo/video capture and synchronous system camera fallback (`src/components/MobileCameraModal.tsx`, `src/lib/fileReader.ts`).