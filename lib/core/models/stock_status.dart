enum StockStatus {
  inStock('in_stock'),
  lowStock('low_stock'),
  outOfStock('out_of_stock');

  const StockStatus(this.value);
  final String value;

  static StockStatus fromString(Object? raw) {
    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'in_stock':
        case 'instock':
          return StockStatus.inStock;
        case 'low_stock':
        case 'lowstock':
          return StockStatus.lowStock;
        case 'out_of_stock':
        case 'outofstock':
          return StockStatus.outOfStock;
      }
    }
    return StockStatus.inStock;
  }
}
