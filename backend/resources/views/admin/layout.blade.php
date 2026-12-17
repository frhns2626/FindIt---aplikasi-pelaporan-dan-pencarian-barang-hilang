<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>@yield('title', 'FindIt Admin')</title>
    <style>
        :root {
            --accent: #26796F;
            --accent-hover: #1E6159;
            --accent-soft: #EBF5F3;
            --bg: #F4F5F7;
            --surface: #FFFFFF;
            --surface-subtle: #F9FAFB;
            --text: #18181B;
            --muted: #64748B;
            --border: #E2E5EA;
            --danger: #B42338;
            --danger-bg: #FEF2F2;
            --danger-border: #FECACA;
            --success: #166B53;
            --success-bg: #ECFDF5;
            --success-border: #A7F3D0;
            --warn: #92400E;
            --warn-bg: #FFFBEB;
            --warn-border: #FDE68A;
        }
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Inter, Roboto, sans-serif;
            background: var(--bg);
            color: var(--text);
            font-size: 13.5px;
            line-height: 1.45;
            display: flex;
            min-height: 100vh;
            -webkit-font-smoothing: antialiased;
        }
        a { color: inherit; }
        .sidebar {
            width: 232px;
            flex-shrink: 0;
            background: #132220;
            border-right: 1px solid #1E322F;
            padding: 18px 12px;
            display: flex;
            flex-direction: column;
            gap: 20px;
            color: #E2ECEA;
        }
        .brand {
            padding: 2px 8px 14px;
            display: flex;
            align-items: center;
            justify-content: space-between;
            border-bottom: 1px solid #223834;
        }
        .brand-left { display: flex; align-items: center; gap: 9px; }
        .brand-mark {
            width: 28px;
            height: 28px;
            border-radius: 6px;
            background: var(--accent);
            color: #FFF;
            font-size: 13px;
            font-weight: 700;
            display: inline-flex;
            align-items: center;
            justify-content: center;
        }
        .brand-name { font-size: 15.5px; font-weight: 700; letter-spacing: -0.02em; color: #FFFFFF; }
        .brand-tag { font-size: 10.5px; font-weight: 600; color: #8CA8A3; text-transform: uppercase; letter-spacing: 0.06em; }
        .nav { display: flex; flex-direction: column; gap: 3px; flex: 1; }
        .nav a {
            display: flex;
            align-items: center;
            gap: 9px;
            padding: 9px 10px;
            border-radius: 6px;
            text-decoration: none;
            color: #9EB5B0;
            font-weight: 500;
            font-size: 13px;
            transition: background 0.15s ease, color 0.15s ease;
        }
        .nav a svg { width: 16px; height: 16px; flex-shrink: 0; opacity: 0.85; }
        .nav a:hover { background: #1C312E; color: #FFFFFF; }
        .nav a.active { background: var(--accent); color: #FFFFFF; font-weight: 600; }
        .nav a.active svg { opacity: 1; }
        .main { flex: 1; display: flex; flex-direction: column; min-width: 0; }
        .topbar {
            background: var(--surface);
            border-bottom: 1px solid var(--border);
            padding: 12px 28px;
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 16px;
            flex-wrap: wrap;
        }
        .topbar h1 { font-size: 16px; font-weight: 600; letter-spacing: -0.01em; }
        .profile-dropdown { position: relative; }
        .profile-dropdown > summary { list-style: none; }
        .profile-dropdown > summary::-webkit-details-marker { display: none; }
        .profile-trigger {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            padding: 4px 10px 4px 5px;
            border: 1px solid var(--border);
            border-radius: 6px;
            background: var(--surface);
            cursor: pointer;
            font-size: 13px;
            font-weight: 500;
            color: var(--text);
            user-select: none;
        }
        .profile-trigger:hover { background: var(--surface-subtle); }
        .profile-avatar {
            width: 24px;
            height: 24px;
            border-radius: 4px;
            background: var(--accent-soft);
            color: var(--accent);
            font-size: 12px;
            font-weight: 700;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            text-transform: uppercase;
        }
        .profile-caret { font-size: 10px; color: var(--muted); }
        .profile-menu {
            position: absolute;
            right: 0;
            top: calc(100% + 6px);
            min-width: 220px;
            background: var(--surface);
            border: 1px solid var(--border);
            border-radius: 8px;
            padding: 6px;
            box-shadow: 0 4px 14px rgba(15, 23, 42, 0.08);
            z-index: 50;
        }
        .profile-menu-info {
            padding: 6px 8px 8px;
            border-bottom: 1px solid var(--border);
            margin-bottom: 4px;
        }
        .profile-menu-info strong { display: block; font-size: 13px; font-weight: 600; color: var(--text); }
        .profile-menu-info span { display: block; font-size: 12px; color: var(--muted); word-break: break-all; }
        .profile-logout-btn {
            width: 100%;
            text-align: left;
            background: transparent;
            border: none;
            padding: 7px 8px;
            border-radius: 5px;
            font-size: 13px;
            font-weight: 500;
            color: var(--danger);
            cursor: pointer;
        }
        .profile-logout-btn:hover { background: var(--danger-bg); }
        .content { padding: 20px 28px 36px; max-width: 1240px; width: 100%; }
        .panel {
            background: var(--surface);
            border: 1px solid var(--border);
            border-radius: 8px;
            padding: 16px 18px;
            margin-bottom: 16px;
        }
        .panel-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 12px;
            margin-bottom: 12px;
            flex-wrap: wrap;
        }
        .panel-title { font-size: 14px; font-weight: 600; color: var(--text); }
        .metrics {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
            gap: 12px;
            margin-bottom: 16px;
        }
        .metric {
            background: var(--surface);
            border: 1px solid var(--border);
            border-top: 3px solid var(--border);
            border-radius: 8px;
            padding: 14px 16px;
        }
        .metric-teal { border-top-color: var(--accent); }
        .metric-blue { border-top-color: #2563EB; }
        .metric-green { border-top-color: var(--success); }
        .metric-rose { border-top-color: var(--danger); }
        .metric-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
        .metric-icon {
            width: 28px;
            height: 28px;
            border-radius: 6px;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            background: var(--surface-subtle);
            color: var(--muted);
        }
        .metric-teal .metric-icon { background: var(--accent-soft); color: var(--accent); }
        .metric-blue .metric-icon { background: #EFF6FF; color: #2563EB; }
        .metric-green .metric-icon { background: var(--success-bg); color: var(--success); }
        .metric-rose .metric-icon { background: var(--danger-bg); color: var(--danger); }
        .metric-icon svg { width: 15px; height: 15px; }
        .metric-label { font-size: 12px; color: var(--muted); font-weight: 500; }
        .metric-value {
            font-size: 24px;
            font-weight: 700;
            letter-spacing: -0.02em;
            font-variant-numeric: tabular-nums;
            margin-top: 6px;
            color: var(--text);
        }
        .metric-sub { font-size: 12px; color: var(--muted); margin-top: 4px; }
        .tabs {
            display: flex;
            flex-wrap: wrap;
            gap: 6px;
            margin-bottom: 14px;
            border-bottom: 1px solid var(--border);
            padding-bottom: 10px;
        }
        .tab {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 6px 11px;
            border-radius: 6px;
            text-decoration: none;
            font-size: 12.5px;
            font-weight: 500;
            color: var(--muted);
            background: var(--surface-subtle);
            border: 1px solid var(--border);
        }
        .tab:hover { color: var(--text); background: #F1F5F9; }
        .tab.active {
            background: var(--accent);
            border-color: var(--accent);
            color: #FFFFFF;
            font-weight: 600;
        }
        .tab-count {
            font-size: 11px;
            font-weight: 600;
            padding: 1px 6px;
            border-radius: 4px;
            background: rgba(15, 23, 42, 0.08);
            font-variant-numeric: tabular-nums;
        }
        .tab.active .tab-count { background: rgba(255, 255, 255, 0.22); color: #FFFFFF; }
        .user-cell { display: flex; align-items: center; gap: 10px; }
        .user-initial {
            width: 30px;
            height: 30px;
            border-radius: 6px;
            background: var(--accent-soft);
            color: var(--accent);
            font-size: 12px;
            font-weight: 700;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
            text-transform: uppercase;
        }
        .table-wrap { overflow-x: auto; }
        table { width: 100%; border-collapse: collapse; font-size: 13px; }
        th, td {
            text-align: left;
            padding: 10px 10px;
            border-bottom: 1px solid var(--border);
            vertical-align: top;
        }
        th {
            color: var(--muted);
            font-weight: 600;
            font-size: 11px;
            text-transform: uppercase;
            letter-spacing: 0.04em;
            background: var(--surface-subtle);
        }
        tbody tr:last-child td { border-bottom: none; }
        tbody tr:hover td { background: var(--surface-subtle); }
        .tag {
            display: inline-block;
            padding: 2px 7px;
            border-radius: 4px;
            font-size: 11px;
            font-weight: 600;
            border: 1px solid transparent;
            line-height: 1.4;
        }
        .tag-aktif { background: var(--accent-soft); color: var(--accent); border-color: #CBE5E0; }
        .tag-terverifikasi { background: var(--success-bg); color: var(--success); border-color: var(--success-border); }
        .tag-ditutup { background: var(--surface-subtle); color: var(--muted); border-color: var(--border); }
        .tag-danger { background: var(--danger-bg); color: var(--danger); border-color: var(--danger-border); }
        .tag-warn { background: var(--warn-bg); color: var(--warn); border-color: var(--warn-border); }
        .btn {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            gap: 5px;
            height: 32px;
            padding: 0 11px;
            border-radius: 6px;
            border: 1px solid transparent;
            font-size: 12.5px;
            font-weight: 500;
            cursor: pointer;
            text-decoration: none;
            white-space: nowrap;
        }
        .btn:disabled { opacity: 0.42; cursor: not-allowed; }
        .btn-primary { background: var(--accent); color: #FFF; }
        .btn-primary:hover:not(:disabled) { background: var(--accent-hover); }
        .btn-outline { background: var(--surface); border-color: var(--border); color: var(--text); }
        .btn-outline:hover:not(:disabled) { background: var(--surface-subtle); }
        .btn-danger { background: var(--surface); border-color: var(--danger-border); color: var(--danger); }
        .btn-danger:hover:not(:disabled) { background: var(--danger-bg); }
        .btn-warn { background: var(--surface); border-color: var(--warn-border); color: var(--warn); }
        .btn-warn:hover:not(:disabled) { background: var(--warn-bg); }
        input[type="text"], input[type="email"], input[type="password"], select {
            height: 32px;
            padding: 0 10px;
            border: 1px solid var(--border);
            border-radius: 6px;
            font-size: 13px;
            background: var(--surface);
            color: var(--text);
        }
        input:focus, select:focus { outline: 2px solid var(--accent-soft); border-color: var(--accent); }
        .toolbar { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
        .row-actions { display: flex; flex-wrap: wrap; gap: 6px; align-items: center; }
        .stack-xs { display: flex; flex-direction: column; gap: 6px; }
        .meta { font-size: 12px; color: var(--muted); margin-top: 2px; }
        .link-title { font-weight: 600; color: var(--text); text-decoration: none; }
        .link-title:hover { color: var(--accent); text-decoration: underline; }
        .empty-row { text-align: center; color: var(--muted); padding: 24px 12px; }
        .form-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(170px, 1fr));
            gap: 10px;
            align-items: end;
        }
        .field label { display: block; font-size: 12px; font-weight: 500; color: var(--muted); margin-bottom: 4px; }
        .field input, .field select { width: 100%; }
        details.inline-drawer > summary { list-style: none; }
        details.inline-drawer > summary::-webkit-details-marker { display: none; }
        .drawer-box {
            margin-top: 6px;
            padding: 8px;
            background: var(--surface-subtle);
            border: 1px solid var(--border);
            border-radius: 6px;
            display: flex;
            gap: 6px;
            align-items: center;
            flex-wrap: wrap;
        }
        .alert {
            padding: 10px 14px;
            border-radius: 6px;
            margin-bottom: 14px;
            font-size: 13px;
            font-weight: 500;
            border: 1px solid transparent;
        }
        .alert-success { background: var(--success-bg); color: var(--success); border-color: var(--success-border); }
        .alert-error { background: var(--danger-bg); color: var(--danger); border-color: var(--danger-border); }
        .split-2 { display: grid; grid-template-columns: repeat(auto-fit, minmax(360px, 1fr)); gap: 16px; }
        .pagination { margin-top: 14px; }
        @media (max-width: 820px) {
            body { flex-direction: column; }
            .sidebar { width: 100%; border-right: none; border-bottom: 1px solid var(--border); padding: 12px; gap: 12px; }
            .nav { flex-direction: row; flex-wrap: wrap; }
            .topbar, .content { padding-left: 16px; padding-right: 16px; }
        }
    </style>
</head>
<body>
    <aside class="sidebar">
        <div class="brand">
            <div class="brand-left">
                <span class="brand-mark">F</span>
                <span class="brand-name">FindIt</span>
            </div>
            <span class="brand-tag">Admin</span>
        </div>
        <nav class="nav">
            <a href="{{ route('admin.dashboard') }}" class="{{ request()->routeIs('admin.dashboard') ? 'active' : '' }}">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/></svg>
                <span>Ringkasan</span>
            </a>
            <a href="{{ route('admin.items.index') }}" class="{{ request()->routeIs('admin.items.*') ? 'active' : '' }}">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M9 5H7a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V7a2 2 0 0 0-2-2h-2"/><rect x="9" y="3" width="6" height="4" rx="1"/><path d="M9 12h6M9 16h4"/></svg>
                <span>Laporan</span>
            </a>
            <a href="{{ route('admin.master.index') }}" class="{{ request()->routeIs('admin.master.*') ? 'active' : '' }}">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M20.59 13.41 13.42 20.58a2 2 0 0 1-2.83 0L2 12V2h10l8.59 8.59a2 2 0 0 1 0 2.82Z"/><circle cx="7" cy="7" r="1.5"/></svg>
                <span>Kategori &amp; Lokasi</span>
            </a>
            <a href="{{ route('admin.users.index') }}" class="{{ request()->routeIs('admin.users.*') ? 'active' : '' }}">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>
                <span>Pengguna</span>
            </a>
            <a href="{{ route('admin.audit') }}" class="{{ request()->routeIs('admin.audit') ? 'active' : '' }}"><span>Riwayat Audit</span></a>
        </nav>
    </aside>

    <div class="main">
        <header class="topbar">
            <h1>@yield('header', 'Ringkasan')</h1>
            <details class="profile-dropdown" id="adminProfileMenu">
                <summary class="profile-trigger">
                    <span class="profile-avatar">{{ mb_substr(auth()->user()->name, 0, 1) }}</span>
                    <span>{{ auth()->user()->name }}</span>
                    <span class="profile-caret">&#9662;</span>
                </summary>
                <div class="profile-menu">
                    <div class="profile-menu-info">
                        <strong>{{ auth()->user()->name }}</strong>
                        <span>{{ auth()->user()->email }}</span>
                    </div>
                    <form method="POST" action="{{ route('admin.logout') }}">
                        @csrf
                        <button type="submit" class="profile-logout-btn">Keluar</button>
                    </form>
                </div>
            </details>
        </header>

        <main class="content">
            @if (session('success'))
                <div class="alert alert-success">{{ session('success') }}</div>
            @endif
            @if ($errors->any())
                <div class="alert alert-error">{{ $errors->first() }}</div>
            @endif

            @yield('content')
        </main>
    </div>

    <script>
        document.addEventListener('click', function (e) {
            var menu = document.getElementById('adminProfileMenu');
            if (menu && menu.open && !menu.contains(e.target)) {
                menu.open = false;
            }
        });
        document.addEventListener('keydown', function (e) {
            if (e.key === 'Escape') {
                var menu = document.getElementById('adminProfileMenu');
                if (menu) menu.open = false;
            }
        });
    </script>
</body>
</html>
