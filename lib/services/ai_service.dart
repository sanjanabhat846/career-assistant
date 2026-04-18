import '../data/company_data.dart';

class AIService {
  static Future<String> analyzeWithCompanies(String text) async {
    List<String> skills = [
      "python",
      "java",
      "flutter",
      "node",
      "mongodb",
      "sql",
      "html",
      "css",
      "react",
      "api"
    ];

    String lower = text.toLowerCase();

    List<String> found = [];

    for (var skill in skills) {
      if (lower.contains(skill)) {
        found.add(skill);
      }
    }

    String result = "Skills: ${found.join(", ")}\n\n";

    result += "Company Matches:\n";

    for (var company in CompanyData.companies) {
      List req = company["skills"];

      int match = req.where((s) => found.contains(s)).length;

      result +=
          "${company["name"]} → ${(match / req.length * 100).toInt()}%\n";
    }

    return result;
  }
}