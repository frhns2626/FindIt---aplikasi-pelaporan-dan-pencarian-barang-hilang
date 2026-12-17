<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Masuk Admin - FindIt</title>
    <style>
        * { box-sizing: border-box; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Inter, Roboto, sans-serif;
            background: #F4F5F7;
            color: #18181B;
            display: flex;
            align-items: center;
            justify-content: center;
            min-height: 100vh;
            margin: 0;
            padding: 16px;
        }
        .box {
            width: 100%;
            max-width: 360px;
            background: #FFFFFF;
            border: 1px solid #E2E5EA;
            border-radius: 8px;
            padding: 28px 24px;
        }
        .brand {
            font-size: 12px;
            font-weight: 600;
            color: #26796F;
            text-transform: uppercase;
            letter-spacing: 0.05em;
            margin-bottom: 6px;
        }
        h1 { font-size: 18px; font-weight: 600; margin: 0 0 4px; color: #18181B; }
        p { font-size: 13px; color: #64748B; margin: 0 0 20px; }
        label { display: block; font-size: 12.5px; font-weight: 500; color: #334155; margin-bottom: 5px; }
        input[type="email"], input[type="password"] {
            width: 100%;
            height: 36px;
            padding: 0 10px;
            border: 1px solid #E2E5EA;
            border-radius: 6px;
            margin-bottom: 14px;
            font-size: 13.5px;
            color: #18181B;
        }
        input:focus { outline: 2px solid #EBF5F3; border-color: #26796F; }
        button {
            width: 100%;
            height: 38px;
            border: none;
            border-radius: 6px;
            background: #26796F;
            color: #FFF;
            font-weight: 600;
            font-size: 13.5px;
            cursor: pointer;
            margin-top: 2px;
        }
        button:hover { background: #1E6159; }
        .err {
            background: #FEF2F2;
            border: 1px solid #FECACA;
            color: #B42338;
            padding: 9px 11px;
            border-radius: 6px;
            font-size: 12.5px;
            margin-bottom: 14px;
            font-weight: 500;
        }
    </style>
</head>
<body>
    <div class="box">
        <div class="brand">FindIt Admin</div>
        <h1>Masuk ke Dashboard</h1>
        <p>Gunakan akun Administrator yang terdaftar.</p>

        @if ($errors->any())
            <div class="err">{{ $errors->first() }}</div>
        @endif

        <form method="POST" action="{{ route('admin.login.submit') }}">
            @csrf
            <label for="email">Email</label>
            <input id="email" type="email" name="email" value="{{ old('email') }}" required autofocus placeholder="admin@findit.ac.id">

            <label for="password">Password</label>
            <input id="password" type="password" name="password" required>

            <button type="submit">Masuk</button>
        </form>
    </div>
</body>
</html>
