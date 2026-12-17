@extends('admin.layout')

@section('title', 'Kategori & Lokasi - FindIt Admin')
@section('header', 'Kategori & Lokasi')

@section('content')
<div class="split-2">
    <div class="panel">
        <div class="panel-header">
            <h2 class="panel-title">Kategori Barang</h2>
        </div>
        <form method="POST" action="{{ route('admin.categories.store') }}" class="toolbar" style="margin-bottom: 14px;">
            @csrf
            <input type="text" name="name" placeholder="Nama kategori baru" required style="flex: 1; min-width: 140px;">
            <input type="text" name="icon" placeholder="Ikon (opsional)" style="width: 110px;">
            <button type="submit" class="btn btn-primary">Tambah</button>
        </form>

        <div class="table-wrap">
            <table>
                <thead>
                    <tr>
                        <th>Nama</th>
                        <th>Slug</th>
                        <th>Dipakai</th>
                        <th>Aksi</th>
                    </tr>
                </thead>
                <tbody>
                    @foreach ($categories as $cat)
                    <tr>
                        <td><strong>{{ $cat->name }}</strong></td>
                        <td class="meta">{{ $cat->slug }}</td>
                        <td>{{ $cat->items_count }} laporan</td>
                        <td>
                            <form method="POST" action="{{ route('admin.categories.destroy', $cat) }}">
                                @csrf
                                @method('DELETE')
                                <button type="submit" class="btn btn-danger" {{ $cat->items_count > 0 ? 'disabled' : '' }}>Hapus</button>
                            </form>
                        </td>
                    </tr>
                    @endforeach
                </tbody>
            </table>
        </div>
    </div>

    <div class="panel">
        <div class="panel-header">
            <h2 class="panel-title">Lokasi Kampus</h2>
        </div>
        <form method="POST" action="{{ route('admin.locations.store') }}" class="toolbar" style="margin-bottom: 14px;">
            @csrf
            <input type="text" name="name" placeholder="Nama lokasi" required style="flex: 1; min-width: 140px;">
            <input type="text" name="campus_zone" placeholder="Zona kampus" style="flex: 1; min-width: 130px;">
            <button type="submit" class="btn btn-primary">Tambah</button>
        </form>

        <div class="table-wrap">
            <table>
                <thead>
                    <tr>
                        <th>Lokasi</th>
                        <th>Zona</th>
                        <th>Dipakai</th>
                        <th>Aksi</th>
                    </tr>
                </thead>
                <tbody>
                    @foreach ($locations as $loc)
                    <tr>
                        <td><strong>{{ $loc->name }}</strong></td>
                        <td>{{ $loc->campus_zone ?: '-' }}</td>
                        <td>{{ $loc->items_count }} laporan</td>
                        <td>
                            <form method="POST" action="{{ route('admin.locations.destroy', $loc) }}">
                                @csrf
                                @method('DELETE')
                                <button type="submit" class="btn btn-danger" {{ $loc->items_count > 0 ? 'disabled' : '' }}>Hapus</button>
                            </form>
                        </td>
                    </tr>
                    @endforeach
                </tbody>
            </table>
        </div>
    </div>
</div>
@endsection
