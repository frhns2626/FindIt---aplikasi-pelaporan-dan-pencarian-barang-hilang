<!doctype html>
<html lang="id"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Pemulihan Password FindIt</title>
<style>body{font:16px system-ui;background:#edf5f2;color:#183b32;margin:0;padding:24px}main{max-width:420px;margin:8vh auto;background:white;padding:28px;border-radius:16px}label{display:block;margin:16px 0 6px}input,button{box-sizing:border-box;width:100%;padding:12px;border:1px solid #b6cec5;border-radius:8px}button{margin-top:22px;background:#26796f;color:white;cursor:pointer}.error{color:#a22}</style></head>
<body><main><h1>Atur Password Baru</h1>
@if(session('status'))<p role="status">{{ session('status') }}</p>@else
@foreach($errors->all() as $error)<p class="error" role="alert">{{ $error }}</p>@endforeach
<form method="POST" action="{{ route('password.update') }}">@csrf
<input type="hidden" name="token" value="{{ $token }}">
<label for="email">Email</label><input id="email" type="email" name="email" value="{{ old('email', $email) }}" required autocomplete="email">
<label for="password">Password baru (minimal 8 karakter)</label><input id="password" type="password" name="password" minlength="8" required autocomplete="new-password">
<label for="confirmation">Ulangi password</label><input id="confirmation" type="password" name="password_confirmation" minlength="8" required autocomplete="new-password">
<button>Simpan Password</button></form>@endif</main></body></html>
