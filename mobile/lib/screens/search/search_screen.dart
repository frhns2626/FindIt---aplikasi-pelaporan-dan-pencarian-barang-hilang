import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_service.dart';
import '../../models/category_model.dart';
import '../../models/item_model.dart';
import '../../models/location_model.dart';
import '../detail/detail_screen.dart';

class SearchScreen extends StatefulWidget {
  final String? initialType;
  final String? initialCategory;
  const SearchScreen({super.key, this.initialType, this.initialCategory});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String selectedType = 'semua';
  String selectedStatus = 'semua';
  int? selectedCategoryId;
  int? selectedLocationId;
  bool isLoading = false;
  bool isLoadingMore = false;
  bool hasMore = false;
  int currentPage = 1;
  int _requestGeneration = 0;
  String? errorMessage;
  List<ItemModel> items = [];
  List<CategoryModel> categories = [];
  List<LocationModel> locations = [];

  final List<String> typeFilters = ['Semua', 'Hilang', 'Ditemukan'];

  @override
  void initState() {
    super.initState();
    if (widget.initialType != null) {
      selectedType = widget.initialType!;
    }
    _scrollController.addListener(_onScroll);
    _initFiltersAndItems();
  }

  @override
  void dispose() {
    searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients ||
        !hasMore ||
        isLoadingMore ||
        isLoading ||
        errorMessage != null) {
      return;
    }
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _fetchItems(loadMore: true);
    }
  }

  Future<void> _initFiltersAndItems() async {
    final results = await Future.wait([
      ApiService().getCategories(),
      ApiService().getLocations(),
    ]);
    if (!mounted) return;
    final fetchedCats = (results[0] as List<CategoryModel>)
        .where((c) => c.slug != 'semua')
        .toList();
    final fetchedLocs = results[1] as List<LocationModel>;

    int? initialCatId;
    if (widget.initialCategory != null) {
      for (final c in fetchedCats) {
        if (c.name.toLowerCase() == widget.initialCategory!.toLowerCase()) {
          initialCatId = c.id;
          break;
        }
      }
    }

    setState(() {
      categories = fetchedCats;
      locations = fetchedLocs;
      selectedCategoryId = initialCatId;
    });

    await _fetchItems();
  }

  Future<void> _fetchItems({bool loadMore = false}) async {
    if (loadMore && (!hasMore || isLoadingMore || isLoading)) {
      return;
    }
    final generation = loadMore ? _requestGeneration : ++_requestGeneration;

    final targetPage = loadMore ? currentPage + 1 : 1;
    setState(() {
      if (loadMore) {
        isLoadingMore = true;
      } else {
        isLoading = true;
        isLoadingMore = false;
        errorMessage = null;
      }
    });

    final api = ApiService();
    final res = await api.getItemsPaged(
      search: searchController.text.trim(),
      type: selectedType.toLowerCase(),
      status: selectedStatus.toLowerCase(),
      categoryId: selectedCategoryId,
      locationId: selectedLocationId,
      page: targetPage,
    );

    if (mounted && generation == _requestGeneration) {
      setState(() {
        if (!res.success) {
          isLoading = false;
          isLoadingMore = false;
          errorMessage = res.error;
          return;
        }
        if (loadMore) {
          final ids = items.map((item) => item.id).toSet();
          items.addAll(res.items.where((item) => ids.add(item.id)));
          isLoadingMore = false;
        } else {
          items = res.items;
          isLoading = false;
        }
        currentPage = res.currentPage;
        hasMore = res.hasMore;
        errorMessage = res.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_rounded,
            color: AppColors.textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Container(
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.inputBg,
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: AppColors.border),
          ),
          child: TextField(
            controller: searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _fetchItems(),
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Cari barang...',
              hintStyle: TextStyle(color: AppColors.textLight, fontSize: 13),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: AppColors.textSecondary,
                size: 18,
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Column(
                children: [
                  Row(
                    children: typeFilters.map((type) {
                      final isSelected =
                          selectedType.toLowerCase() == type.toLowerCase();
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () {
                            setState(() => selectedType = type.toLowerCase());
                            _fetchItems();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : const Color(0xFFF1F2F6),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              type,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 10),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int?>(
                              value: selectedCategoryId,
                              hint: const Text(
                                'Kategori',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text('Semua Kategori'),
                                ),
                                ...categories.map((cat) {
                                  return DropdownMenuItem<int?>(
                                    value: cat.id,
                                    child: Text(cat.name),
                                  );
                                }),
                              ],
                              onChanged: (val) {
                                setState(() => selectedCategoryId = val);
                                _fetchItems();
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int?>(
                              value: selectedLocationId,
                              hint: const Text(
                                'Lokasi',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text('Semua Lokasi'),
                                ),
                                ...locations.map((loc) {
                                  return DropdownMenuItem<int?>(
                                    value: loc.id,
                                    child: Text(loc.name),
                                  );
                                }),
                              ],
                              onChanged: (val) {
                                setState(() => selectedLocationId = val);
                                _fetchItems();
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selectedStatus,
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'semua',
                                  child: Text('Semua Status'),
                                ),
                                DropdownMenuItem(
                                  value: 'aktif',
                                  child: Text('Aktif'),
                                ),
                                DropdownMenuItem(
                                  value: 'terverifikasi',
                                  child: Text('Terverifikasi'),
                                ),
                                DropdownMenuItem(
                                  value: 'ditutup',
                                  child: Text('Ditutup'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => selectedStatus = val);
                                  _fetchItems();
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              errorMessage ?? 'Tidak ada barang yang cocok.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: errorMessage != null
                                    ? AppColors.error
                                    : AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            if (errorMessage != null) ...[
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _fetchItems,
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 16,
                                ),
                                label: const Text('Coba Lagi'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        if (errorMessage != null)
                          TextButton.icon(
                            onPressed: () => _fetchItems(loadMore: true),
                            icon: const Icon(Icons.refresh),
                            label: Text(errorMessage!),
                          ),
                        Expanded(
                          child: GridView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 0.76,
                                ),
                            itemCount: items.length,
                            itemBuilder: (context, index) {
                              final item = items[index];
                              final isHilang = item.type == 'hilang';

                              return GestureDetector(
                                onTap: () async {
                                  final changed = await Navigator.push<bool>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => DetailScreen(item: item),
                                    ),
                                  );
                                  if (changed == true && mounted) {
                                    _fetchItems();
                                  }
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(15),
                                                ),
                                            child: Image.network(
                                              item.imageUrl,
                                              height: 120,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (
                                                    context,
                                                    error,
                                                    stackTrace,
                                                  ) => Container(
                                                    height: 120,
                                                    color: AppColors.accent,
                                                    child: const Icon(
                                                      Icons
                                                          .inventory_2_outlined,
                                                      color: AppColors.primary,
                                                      size: 30,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                          Positioned(
                                            top: 8,
                                            right: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: isHilang
                                                    ? AppColors.tagHilangBg
                                                    : AppColors.tagDitemukanBg,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                isHilang
                                                    ? 'Hilang'
                                                    : 'Ditemukan',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: isHilang
                                                      ? AppColors.tagHilang
                                                      : AppColors.tagDitemukan,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${isHilang ? 'Hilang' : 'Ditemukan'} • ${item.dateFormatted ?? ''}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        if (isLoadingMore)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else if (hasMore)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: OutlinedButton(
                              onPressed: () => _fetchItems(loadMore: true),
                              child: const Text('Muat Lebih Banyak'),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
