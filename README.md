# TeamPulse — Team Task, Live Status, Chat & File Sharing App

A clean, professional Flutter mobile app built for small teams to manage tasks, see what every teammate is currently working on, chat in real time, and share files.

## Features

- **Live Team Status Board (`Team` tab)**
  - Everyone can see every member's live availability (`Available`, `Working`, `In a Meeting`, `Focused / Busy`, `Away`, `Offline`), what they are doing right now, and their active tasks.
  - One-tap status updater with optional link to an active assigned task.
  - Role badges (`Team Leader` / `Team Member`), quick Direct Message, and Leader task assignment directly from a teammate's profile.
- **Task Management & Any Custom Status (`Tasks` tab)**
  - Team Leaders can create, edit, delete, and assign tasks to any team member.
  - Everyone can view all team tasks or filter by **My Tasks**, **Team Member**, **Search**, or **Status**.
  - Team members can update task status with one tap — e.g. from **`Current`** to **`Done (Successful)`** — or choose **any** status.
  - **Custom Status Manager**: Create, customize (color, icon, completion state), and remove any custom status (e.g., `Waiting for Client`, `QA Testing`, `On Hold`).
  - Task detail view with comments/updates and attached files.
- **Real-Time Team Chat, Voice Notes & Direct Messages (`Chat` tab)**
  - Zero-delay **WebSocket** communication (Supabase Realtime WebSocket Broadcast + incremental Postgres sync + optimistic UI updates) with live **`Live WS`** connection badge and real-time **typing / voice-recording indicators**.
  - `# General` team channel + ability to create additional team channels.
  - 1-on-1 Direct Messages with any team member.
  - **Voice Notes / Voice Messages**: Tap the microphone button to record and send audio voice notes with inline waveform playback.
  - Attach and share files directly inside messages with inline previews.
- **Shared Files Hub (`Files` tab)**
  - Central searchable hub of all files shared in chat, tasks, or uploaded directly.
  - Filter by `All`, `Documents`, `Images`, or `Other`.
- **Two Ready-to-Use Modes**
  - **Instant Local Workspace**: Works immediately out of the box with zero setup (persisted on device). Includes a quick profile switcher in Settings so you can test both Team Leader and Team Member flows.
  - **Supabase Live Cloud Sync**: Real-time PostgreSQL sync, Authentication, Row Level Security (RLS), and Supabase Storage for file sharing across your team's phones.

## Running Locally (Zero Setup)

```bash
flutter pub get
flutter run
```

Tap **Open Team Workspace** to start right away.

## Connecting Supabase for Live Multi-Device Team Sync

1. Create a free project at [supabase.com](https://supabase.com).
2. Open **SQL Editor** in your Supabase dashboard, paste the contents of [`supabase/schema.sql`](supabase/schema.sql), and click **Run**.
   - This creates all tables (`profiles`, `task_statuses`, `tasks`, `task_comments`, `channels`, `messages`, `shared_files`), Row Level Security policies, Realtime publications, the `team-files` storage bucket, and default statuses (`To Do`, `Current`, `In Review`, `Blocked`, `Done (Successful)`).
3. In your Supabase dashboard, go to **Project Settings → API** and copy your **Project URL** and **anon public key**.
4. Either:
   - Enter them directly in the app (**Connect Supabase Cloud Sync** on the welcome screen or in **Settings**), **or**
   - Pass them at build/run time:
     ```bash
     flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
     ```
5. The first teammate who signs up automatically becomes **Team Leader**. Additional teammates sign up and immediately appear in the live team list.
