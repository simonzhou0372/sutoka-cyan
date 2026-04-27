class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.membershipLabel,
    required this.favoriteCount,
  });

  final String id;
  final String displayName;
  final String membershipLabel;
  final int favoriteCount;
}
