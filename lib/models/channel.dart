/// Канал — строка из массива GET `/channels`, обёрнутая в тип.
class Channel {
  const Channel(this.name);

  final String name;

  factory Channel.parse(dynamic value) {
    if (value is! String || value.trim().isEmpty) {
      throw const FormatException('Channel name must be a non-empty string');
    }
    return Channel(value);
  }

  @override
  bool operator ==(Object other) => other is Channel && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
