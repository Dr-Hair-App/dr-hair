import 'package:dr_hair/features/shop/data/models/product_model.dart';
import 'package:dr_hair/features/shop/data/models/category_model.dart';

abstract class ProductRepository {
  Future<({List<ProductItem> items, bool hasMore, int total})> getProducts({
    String? category,
    String? rootCause,
    String? query,
    int page = 1,
    int limit = 16,
    bool forceRefresh = false,
  });

  Future<ProductItem?> getProductById(String id, {bool forceRefresh = false});

  Future<List<CategoryItem>> getCategories({String? type});
}
