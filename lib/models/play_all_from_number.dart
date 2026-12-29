class PlayAllFromNumber {
  int playAllFromNumber;

  PlayAllFromNumber({
    this.playAllFromNumber = 0,
  });

  PlayAllFromNumber.fullConstructor({
    required this.playAllFromNumber,
  });

  factory PlayAllFromNumber.fromJson(Map<String, dynamic> json) {
    return PlayAllFromNumber.fullConstructor(
      playAllFromNumber:
          json['playAllFromNumber'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'playAllFromNumber':
          playAllFromNumber,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is PlayAllFromNumber && other.playAllFromNumber == playAllFromNumber);

  @override
  int get hashCode => playAllFromNumber;
}