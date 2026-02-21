class User {
  final String id;
  final String email;
  final String password;
  final String role;
  final String name;
  final String jobTitle;
  final String phone;
  final String branch;

  User({
    required this.id,
    required this.email,
    required this.password,
    required this.role,
    required this.name,
    this.jobTitle = "فني صيانة عام",
    this.phone = "33998877",
    this.branch = "الفرع الرئيسي - المنامة",
  });
}
