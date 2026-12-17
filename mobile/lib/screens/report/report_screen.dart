import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_service.dart';
import '../../core/utils/photo_picker.dart';
import '../../models/category_model.dart';
import '../../models/location_model.dart';

class ReportScreen extends StatefulWidget {
  final String initialType;
  final VoidCallback? onReportSubmitted;

  const ReportScreen({
    super.key,
    this.initialType = 'hilang',
    this.onReportSubmitted,
  });

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late String selectedType;
  final TextEditingController nameController = TextEditingController();
  final TextEditingController specificLocationController =
      TextEditingController();
  final TextEditingController descController = TextEditingController();
  DateTime selectedDate = DateTime.now();

  List<CategoryModel> categories = [];
  List<LocationModel> locations = [];
  int? selectedCategoryId;
  int? selectedLocationId;
  bool isLoadingMaster = true;
  bool isEntrustedToOfficer = false;

  final List<PickedPhoto> _pickedPhotos = [];
  bool isSubmitting = false;

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    selectedType = widget.initialType;
    _loadMasterData();
  }

  @override
  void dispose() {
    nameController.dispose();
    specificLocationController.dispose();
    descController.dispose();
    super.dispose();
  }

  Future<void> _loadMasterData() async {
    setState(() => isLoadingMaster = true);
    final results = await Future.wait([
      ApiService().getCategories(),
      ApiService().getLocations(),
    ]);
    if (!mounted) return;
    final fetchedCats = (results[0] as List<CategoryModel>)
        .where((c) => c.slug != 'semua')
        .toList();
    final fetchedLocs = results[1] as List<LocationModel>;
    setState(() {
      categories = fetchedCats;
      locations = fetchedLocs;
      selectedCategoryId = fetchedCats.isNotEmpty ? fetchedCats.first.id : null;
      selectedLocationId = fetchedLocs.isNotEmpty ? fetchedLocs.first.id : null;
      isLoadingMaster = false;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_pickedPhotos.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal 5 foto per laporan.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    void showError(String message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.error),
      );
    }

    final picked = source == ImageSource.camera
        ? await PhotoPickerHelper.pickFromCamera(
            context,
            picker: _picker,
            onError: showError,
          )
        : await PhotoPickerHelper.pickFromGallery(
            picker: _picker,
            onError: showError,
          );

    if (picked != null && mounted) {
      setState(() {
        if (_pickedPhotos.length < 5) {
          _pickedPhotos.add(picked);
        }
      });
    }
  }

  void _showImageSourceModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Tambah Foto Barang',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih sumber foto barang hilang atau temuan:',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.camera_alt_outlined,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  title: const Text(
                    'Ambil Foto Langsung (Kamera)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Gunakan kamera perangkat untuk mengambil foto',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.camera);
                  },
                ),
                const Divider(height: 16, color: AppColors.border),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.photo_library_outlined,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  title: const Text(
                    'Pilih dari Galeri',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Unggah foto yang tersimpan di perangkat',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: AppColors.primary),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => selectedDate = picked);
    }
  }

  Future<void> _handleSubmit() async {
    final name = nameController.text.trim();
    final specLocation = specificLocationController.text.trim();

    if (name.isEmpty ||
        selectedCategoryId == null ||
        selectedLocationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap lengkapi nama barang, kategori, dan lokasi.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => isSubmitting = true);

    final result = await ApiService().createReport(
      title: name,
      type: selectedType,
      categoryId: selectedCategoryId!,
      locationId: selectedLocationId!,
      incidentDate: DateFormat('yyyy-MM-dd').format(selectedDate),
      description: descController.text.trim(),
      specificLocation: specLocation,
      isEntrusted: selectedType == 'ditemukan' && isEntrustedToOfficer,
      photos: _pickedPhotos,
    );

    if (!mounted) return;
    setState(() => isSubmitting = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? AppColors.success : AppColors.error,
      ),
    );

    if (result.success) {
      nameController.clear();
      specificLocationController.clear();
      descController.clear();
      setState(() {
        _pickedPhotos.clear();
        isEntrustedToOfficer = false;
      });
      if (Navigator.canPop(context)) {
        Navigator.pop(context, true);
      } else {
        widget.onReportSubmitted?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHilang = selectedType == 'hilang';
    final isPetugas = ApiService().currentUser?.isPetugas ?? false;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_rounded,
                  color: AppColors.textPrimary,
                  size: 20,
                ),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: Text(
          isHilang ? 'Laporkan Barang Hilang' : 'Laporkan Barang Ditemukan',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Segmented Toggle: [Barang Hilang | Barang Ditemukan]
              Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F2F6),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() {
                          selectedType = 'hilang';
                          isEntrustedToOfficer = false;
                        }),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isHilang
                                ? AppColors.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Barang Hilang',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: isHilang
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => selectedType = 'ditemukan'),
                        child: Container(
                          decoration: BoxDecoration(
                            color: !isHilang
                                ? AppColors.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Barang Ditemukan',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: !isHilang
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (isPetugas && !isHilang) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.accent),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Catat sebagai Barang Titipan Petugas',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    subtitle: const Text(
                      'Barang dititipkan di pos petugas dan Anda menjadi penanggung jawab verifikasi klaim.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    activeThumbColor: AppColors.primary,
                    value: isEntrustedToOfficer,
                    onChanged: (val) =>
                        setState(() => isEntrustedToOfficer = val),
                  ),
                ),
              ],

              const SizedBox(height: 18),
              _buildPhotoUploadSection(),
              const SizedBox(height: 18),

              _buildFieldLabel('Nama Barang *'),
              _buildTextInput(
                controller: nameController,
                hintText: isHilang
                    ? 'Contoh: Dompet Hitam'
                    : 'Contoh: Headphone Sony',
              ),

              const SizedBox(height: 14),
              if (!isLoadingMaster && (categories.isEmpty || locations.isEmpty))
                TextButton.icon(
                  onPressed: _loadMasterData,
                  icon: const Icon(Icons.refresh),
                  label: const Text(
                    'Kategori/lokasi belum tersedia. Coba muat ulang atau hubungi Admin.',
                  ),
                ),
              _buildFieldLabel('Kategori *'),
              if (isLoadingMaster)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: LinearProgressIndicator(color: AppColors.primary),
                )
              else if (categories.isEmpty)
                OutlinedButton.icon(
                  onPressed: _loadMasterData,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Muat Ulang Kategori & Lokasi'),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.inputBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: selectedCategoryId,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textSecondary,
                      ),
                      items: categories.map((cat) {
                        return DropdownMenuItem<int>(
                          value: cat.id,
                          child: Text(
                            cat.name,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => selectedCategoryId = val);
                        }
                      },
                    ),
                  ),
                ),

              const SizedBox(height: 14),
              _buildFieldLabel(
                isHilang ? 'Area Lokasi Kejadian *' : 'Area Lokasi Ditemukan *',
              ),
              if (!isLoadingMaster && locations.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.inputBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: selectedLocationId,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textSecondary,
                      ),
                      items: locations.map((loc) {
                        return DropdownMenuItem<int>(
                          value: loc.id,
                          child: Text(
                            loc.name,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => selectedLocationId = val);
                        }
                      },
                    ),
                  ),
                ),

              const SizedBox(height: 14),
              _buildFieldLabel('Detail Lokasi Spesifik'),
              _buildTextInput(
                controller: specificLocationController,
                hintText: isHilang
                    ? 'Contoh: Meja baca lantai 2'
                    : 'Contoh: Pos Satpam / Ruang A.201',
              ),

              const SizedBox(height: 14),
              _buildFieldLabel(
                isHilang ? 'Tanggal Kejadian *' : 'Tanggal Ditemukan *',
              ),
              GestureDetector(
                onTap: _selectDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.inputBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        DateFormat('dd MMM yyyy').format(selectedDate),
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Icon(
                        Icons.calendar_month_outlined,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),
              _buildFieldLabel('Deskripsi'),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.inputBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: TextField(
                  controller: descController,
                  maxLines: 4,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Jelaskan detail barang...',
                    hintStyle: TextStyle(
                      color: AppColors.textLight,
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(14),
                  ),
                ),
              ),

              const SizedBox(height: 26),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: isSubmitting ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                    elevation: 0,
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Laporkan',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoUploadSection() {
    if (_pickedPhotos.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Foto Barang (${_pickedPhotos.length}/5)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (_pickedPhotos.length < 5)
                TextButton.icon(
                  onPressed: _showImageSourceModal,
                  icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                  label: const Text(
                    'Tambah Foto',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount:
                  _pickedPhotos.length + (_pickedPhotos.length < 5 ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                if (index == _pickedPhotos.length) {
                  return GestureDetector(
                    onTap: _showImageSourceModal,
                    child: Container(
                      width: 104,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            color: AppColors.primary,
                            size: 26,
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tambah',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final photo = _pickedPhotos[index];
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        photo.bytes,
                        width: 112,
                        height: 112,
                        fit: BoxFit.cover,
                      ),
                    ),
                    if (index == 0)
                      Positioned(
                        bottom: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Utama',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _pickedPhotos.removeAt(index)),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.9),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    }

    return GestureDetector(
      onTap: _showImageSourceModal,
      child: Container(
        height: 124,
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: AppColors.primary,
                size: 24,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tambah Foto (Maks. 5)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Ambil dari Kamera atau Pilih dari Galeri',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildTextInput({
    required TextEditingController controller,
    required String hintText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: controller,
        style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: AppColors.textLight, fontSize: 14),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }
}
