class Playlist {
  final String id;
  final String name;
  final List<String> trackPaths;

  Playlist({
    required this.id,
    required this.name,
    required this.trackPaths,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'trackPaths': trackPaths,
    };
  }

  factory Playlist.fromJson(Map<String, dynamic> json) {
    return Playlist(
      id: json['id'] as String,
      name: json['name'] as String,
      trackPaths: List<String>.from(json['trackPaths'] as List),
    );
  }

  Playlist copyWith({
    String? id,
    String? name,
    List<String>? trackPaths,
  }) {
    return Playlist(
      id: id ?? this.id,
      name: name ?? this.name,
      trackPaths: trackPaths ?? this.trackPaths,
    );
  }
}
