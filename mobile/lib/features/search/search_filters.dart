class SearchFilters {
  const SearchFilters({
    this.keyword = '',
    this.minPrice,
    this.maxPrice,
    this.roomType = '',
    this.genderRule = '',
    this.universityId = '',
    this.maxDistance,
    this.sort = 'newest',
  });

  final String keyword;
  final double? minPrice;
  final double? maxPrice;
  final String roomType;
  final String genderRule;
  final String universityId;
  final double? maxDistance;
  final String sort;

  SearchFilters copyWith({
    String? keyword,
    double? minPrice,
    double? maxPrice,
    String? roomType,
    String? genderRule,
    String? universityId,
    double? maxDistance,
    String? sort,
    bool clearPrice = false,
    bool clearDistance = false,
  }) {
    return SearchFilters(
      keyword: keyword ?? this.keyword,
      minPrice: clearPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearPrice ? null : (maxPrice ?? this.maxPrice),
      roomType: roomType ?? this.roomType,
      genderRule: genderRule ?? this.genderRule,
      universityId: universityId ?? this.universityId,
      maxDistance: clearDistance ? null : (maxDistance ?? this.maxDistance),
      sort: sort ?? this.sort,
    );
  }

  Map<String, dynamic> toMap() => {
        'keyword': keyword,
        'minPrice': minPrice,
        'maxPrice': maxPrice,
        'roomType': roomType,
        'genderRule': genderRule,
        'universityId': universityId,
        'maxDistance': maxDistance,
        'sort': sort,
      };

  factory SearchFilters.fromMap(Map<String, dynamic> map) {
    return SearchFilters(
      keyword: (map['keyword'] ?? '').toString(),
      minPrice: map['minPrice'] == null ? null : double.tryParse(map['minPrice'].toString()),
      maxPrice: map['maxPrice'] == null ? null : double.tryParse(map['maxPrice'].toString()),
      roomType: (map['roomType'] ?? '').toString(),
      genderRule: (map['genderRule'] ?? '').toString(),
      universityId: (map['universityId'] ?? '').toString(),
      maxDistance: map['maxDistance'] == null ? null : double.tryParse(map['maxDistance'].toString()),
      sort: (map['sort'] ?? 'newest').toString(),
    );
  }
}
