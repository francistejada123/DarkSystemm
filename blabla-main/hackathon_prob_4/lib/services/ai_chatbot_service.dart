import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AiChatbotService {
    // Helper: Extract keywords for category matching
    static final List<String> _categoryKeywords = [
      'exam', 'quiz', 'assignment', 'project', 'attendance', 'permission', 'absence', 'test', 'grade', 'failed', 'review',
      'academic', 'welfare', 'counseling', 'mental', 'stress', 'anxiety', 'bullying', 'harassment', 'abuse', 'personal',
      'family', 'relationship', 'emergency', 'financial', 'tuition', 'fee', 'payment', 'scholarship', 'grant', 'aid',
      'budget', 'money', 'expense', 'loan', 'debt', 'borrow'
    ];

    // Helper: Check if two texts share any category keyword
    static bool _isRelated(String a, String b) {
      final aLower = a.toLowerCase();
      final bLower = b.toLowerCase();
      for (final kw in _categoryKeywords) {
        if (aLower.contains(kw) && bLower.contains(kw)) {
          return true;
        }
      }
      return false;
    }

    // Helper: Remove markdown headers (###, ##, #) from AI response
    static String _stripMarkdownHeaders(String text) {
      final lines = text.split('\n');
      final buffer = StringBuffer();
      for (final line in lines) {
        final trimmed = line.trimLeft();
        if (trimmed.startsWith('### ')) {
          buffer.writeln(trimmed.substring(4));
        } else if (trimmed.startsWith('## ')) {
          buffer.writeln(trimmed.substring(3));
        } else if (trimmed.startsWith('# ')) {
          buffer.writeln(trimmed.substring(2));
        } else {
          buffer.writeln(line);
        }
      }
      return buffer.toString().trim();
    }
  static const String _apiKeyStorageKey = 'AIzaSyAJgczGI8z6zaZmzCy1Yp99y07AmyUt-Pg';
  static String? _apiKey;

  static void setApiKey(String apiKey) {
    _apiKey = apiKey;
    _saveApiKeyToStorage(apiKey);
  }

  static Future<void> loadApiKeyFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _apiKey = prefs.getString(_apiKeyStorageKey);
      if (_apiKey != null && _apiKey!.isNotEmpty) {
        debugPrint('Gemini API key loaded from storage.');
      }
    } catch (e) {
      debugPrint('Error loading API key from storage: $e');
    }
  }

  static Future<void> _saveApiKeyToStorage(String apiKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_apiKeyStorageKey, apiKey);
      debugPrint('Gemini API key saved to storage.');
    } catch (e) {
      debugPrint('Error saving API key: $e');
    }
  }

  static Future<void> clearApiKey() async {
    _apiKey = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_apiKeyStorageKey);
      debugPrint('Gemini API key cleared.');
    } catch (e) {
      debugPrint('Error clearing API key: $e');
    }
  }

  static String? getApiKey() {
    return _apiKey;
  }

    static Future<String> generateResponse(
      String userMessage, String context) async {
    // Check if the context is related to allowed categories
    final normalized = context.toLowerCase();
    final isAllowedCategory = 
        normalized.contains('exam') || normalized.contains('quiz') || 
        normalized.contains('assignment') || normalized.contains('project') ||
        normalized.contains('attendance') || normalized.contains('permission') || 
        normalized.contains('absence') || normalized.contains('test') || 
        normalized.contains('grade') || normalized.contains('failed') || 
        normalized.contains('review') || normalized.contains('academic') ||
        normalized.contains('welfare') || normalized.contains('counseling') || 
        normalized.contains('mental') || normalized.contains('stress') || 
        normalized.contains('anxiety') || normalized.contains('bullying') || 
        normalized.contains('harassment') || normalized.contains('abuse') ||
        normalized.contains('personal') || normalized.contains('family') || 
        normalized.contains('relationship') || normalized.contains('emergency') ||
        normalized.contains('financial') || normalized.contains('tuition') || 
        normalized.contains('fee') || normalized.contains('payment') ||
        normalized.contains('scholarship') || normalized.contains('grant') || 
        normalized.contains('aid') || normalized.contains('budget') || 
        normalized.contains('money') || normalized.contains('expense') ||
        normalized.contains('loan') || normalized.contains('debt') || 
        normalized.contains('borrow');

    if (!isAllowedCategory) {
      debugPrint('Ticket description is not related to allowed categories. Returning error message.');
      return _generateFallbackResponse(context);
    }

    if (!isAllowedCategory) {
      debugPrint('Ticket description is not related to allowed categories. Returning error message.');
      return _stripMarkdownHeaders(_generateFallbackResponse(context));
    }

    // 2. Check if the user feedback is related to the ticket description
    if (!_isRelated(userMessage, context)) {
      return 'Sorry, I cannot provide advice because your feedback is not related to the ticket description.';
    }

    // 3. Proceed as usual, but strip markdown headers from the AI response
    if (_apiKey == null || _apiKey!.isEmpty) {
      debugPrint('Gemini API key not set. Using local fallback response.');
      return _stripMarkdownHeaders(_generateFallbackResponse(context));
    }

    try {
      final model =
          GenerativeModel(model: 'gemini-1.5-flash', apiKey: _apiKey!);

      final prompt = '''
You are a helpful study and support assistant for a student concern ticketing system. The ticket description is the only reliable source of the student's problem. Use only the ticket description to understand the issue and create your response.

Problem Description: $context

Ignore unrelated chat or user message content unless it is directly referenced in the description.

If the description mentions exams, quizzes, failed tests, low grades, difficulty preparing, or anxiety about performance, generate a concrete improvement plan specific to that academic event.

If the description mentions welfare concerns like counseling, mental health, bullying, or personal issues, provide supportive guidance and recommend professional help.

If the description mentions financial concerns like tuition, fees, scholarships, or budget issues, provide practical financial guidance.

If the description is not academic, welfare, or financial, respond with an error message stating that the AI assistant can only help with academics, welfare, or financial concerns.

Please provide exactly these sections in markdown:
Understanding
Briefly acknowledge the student's situation from the description.

Response
Give a helpful, empathetic answer that directly addresses the issue.

Improvement Plan
If this is an academic, welfare, or financial issue, provide specific steps the student can follow to improve.
If it is not any of these, write 'Not applicable.'

Next Steps
Recommend the next actions the student should take or what the school team can do.

Additional Support
Offer extra resources or support options if relevant.
''';

      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);

      final aiText = response.text;
      if (aiText == null || aiText.trim().isEmpty) {
        debugPrint('Gemini response empty, using local fallback response.');
        return _stripMarkdownHeaders(_generateFallbackResponse(context));
      }

      return _stripMarkdownHeaders(aiText);
    } catch (e) {
      debugPrint('AI Chatbot Error: $e');
      return _stripMarkdownHeaders(_generateFallbackResponse(context));
    }
  }
  // Fallback response generator (standalone function)
  static String _generateFallbackResponse(String context) {
    final normalized = context.toLowerCase();
    final isQuiz = normalized.contains('quiz');
    final isExam = normalized.contains('exam');
    final isAssignment = normalized.contains('assignment') || normalized.contains('project');
    final isAttendance = normalized.contains('attendance') || normalized.contains('permission') || normalized.contains('absence');
    final isCounseling = normalized.contains('counseling') || normalized.contains('mental') || normalized.contains('stress') || normalized.contains('anxiety');
    final isBullying = normalized.contains('bullying') || normalized.contains('harassment') || normalized.contains('abuse');
    final isPersonal = normalized.contains('personal') || normalized.contains('family') || normalized.contains('relationship') || normalized.contains('emergency');
    final isWelfare = normalized.contains('welfare') || isCounseling || isBullying || isPersonal;
    final isTuition = normalized.contains('tuition') || normalized.contains('fee') || normalized.contains('payment');
    final isScholarship = normalized.contains('scholarship') || normalized.contains('grant') || normalized.contains('financial aid');
    final isBudget = normalized.contains('budget') || normalized.contains('money') || normalized.contains('financial') || normalized.contains('expense');
    final isLoan = normalized.contains('loan') || normalized.contains('debt') || normalized.contains('borrow');
    final isFinancial = normalized.contains('financial') || isTuition || isScholarship || isBudget || isLoan;
    final isAcademic = isQuiz || isExam || isAssignment || normalized.contains('test') || normalized.contains('grade') || normalized.contains('failed') || normalized.contains('review');

    String understanding;
    String response;
    String improvementPlan;
    String nextSteps;
    String additionalSupport;

    if (isQuiz) {
      understanding = 'I understand this concern is about a quiz or short test. The student is worried about quiz performance or passing the quiz.';
      response = 'To improve your quiz performance, focus on the specific topics covered, review your class notes, practice sample questions, and make a short study plan for the upcoming quiz. Use quick review sessions and ask your teacher for clarification on any unclear items.';
      improvementPlan = '1. List the quiz topics and identify weak areas.\n2. Review notes and key concepts for each topic.\n3. Practice sample questions or previous quizzes.\n4. Create short, focused study sessions.\n5. Ask your teacher for help on the most challenging items.';
      nextSteps = 'Start by organizing the quiz topics, review them in short sessions, and practice sample problems. Reach out to your teacher if something is unclear.';
      additionalSupport = 'Use flashcards, group study with classmates, and keep a calm mindset before the quiz.';
    } else if (isExam) {
      understanding = 'I understand this concern is about an exam or academic performance issue. The student is worried about failing or not passing the exam.';
      response = 'To improve your exam results, focus on the topics you find most difficult, review past exams or practice questions, create a study schedule, ask your teacher for clarification, and practice active recall. Break study sessions into smaller, consistent blocks and test yourself often.';
      improvementPlan = '1. Review past exam questions and notes.\n2. Identify weak topics and study them first.\n3. Make a study timetable.\n4. Practice with mock exams under timed conditions.\n5. Ask teachers or tutors for extra help if needed.';
      nextSteps = 'Make a study plan, review mistake areas, and schedule regular practice sessions. Reach out to a teacher or tutor if you need extra guidance.';
      additionalSupport = 'Consider joining a study group, using revision guides, and taking short breaks to keep your focus strong.';
    } else if (isAssignment) {
      understanding = 'I understand this concern is about an assignment or project. The student needs support with completing or improving their work.';
      response = 'For assignments and projects, start by breaking the task into smaller pieces, setting deadlines for each part, and asking your teacher for clarification on the requirements. Plan enough time for research, drafting, and review.';
      improvementPlan = '1. Clarify the assignment requirements.\n2. Break the work into smaller tasks.\n3. Set a timeline for each task.\n4. Complete a draft and review it.\n5. Ask for feedback from your teacher or classmates.';
      nextSteps = 'Write down the assignment steps, set a simple schedule, and begin the first part right away. Check your work before submitting.';
      additionalSupport = 'Use available resources such as textbooks, library materials, or teacher office hours.';
    } else if (isAttendance) {
      understanding = 'I understand this concern is about attendance or permission issues. The student is seeking guidance related to attendance or absence.';
      response = 'For attendance issues, follow school policies, communicate clearly with your teacher or administrator, and provide any required documents or explanations. Make sure you understand what is needed to correct the attendance record.';
      improvementPlan = '1. Identify the attendance requirement or missing document.\n2. Contact the teacher or admin responsible.\n3. Prepare the necessary explanation or permission slip.\n4. Submit the form or request promptly.\n5. Follow up to confirm the record is updated.';
      nextSteps = 'Speak with your teacher or school office, submit any required notes, and follow the attendance process carefully.';
      additionalSupport = 'Keep copies of all documents and communicate politely with school staff.';
    } else if (isWelfare) {
      understanding = 'I understand this concern involves student welfare or personal support needs. The student is dealing with counseling, mental health, bullying, or personal issues.';
      response = 'For welfare concerns, it\'s important to seek appropriate support from counselors, trusted adults, or school welfare officers. You don\'t have to handle these issues alone - professional help is available.';
      improvementPlan = '1. Identify the specific welfare concern (counseling, mental health, bullying, personal issues).\n2. Contact the school counselor or welfare officer.\n3. Share your concerns openly and honestly.\n4. Follow through with recommended support or counseling sessions.\n5. Build a support network with trusted friends or family.';
      nextSteps = 'Reach out to the school counselor immediately, attend scheduled counseling sessions, and keep communication open with supportive staff.';
      additionalSupport = 'Consider school counseling services, mental health hotlines, or peer support groups for additional help.';
    } else if (isFinancial) {
      understanding = 'I understand this concern is about financial difficulties or payment issues. The student needs support with tuition, fees, scholarships, or financial planning.';
      response = 'For financial concerns, explore available scholarships, payment plans, or financial aid options. The school may have resources to help with tuition, fees, or emergency financial support.';
      improvementPlan = '1. Identify the specific financial need (tuition, fees, scholarship, budget).\n2. Contact the school\'s financial aid or bursar office.\n3. Gather required documents for financial aid applications.\n4. Apply for available scholarships or payment plans.\n5. Create a basic budget to manage expenses.';
      nextSteps = 'Visit the financial aid office, submit financial aid applications, and discuss payment options with the school administration.';
      additionalSupport = 'Look into government scholarships, part-time work opportunities, or community financial assistance programs.';
    } else if (isAcademic) {
      understanding = 'I understand this concern is about academic performance or a study-related issue.';
      response = 'To improve academic performance, identify the main challenge, review your notes, ask for clarification on difficult topics, and create a consistent study routine. Practicing regularly and staying organized will help.';
      improvementPlan = '1. Determine the academic challenge.\n2. Review notes and identify weak topics.\n3. Create a repeatable study routine.\n4. Practice problems or sample questions.\n5. Ask for help when needed.';
      nextSteps = 'Focus on the specific academic issue, make a plan, and seek support from a teacher or tutor.';
      additionalSupport = 'Consider study groups, tutoring services, or review materials to reinforce learning.';
    } else {
      understanding = 'Error: This concern is not related to academics, welfare, or financial issues.';
      response = 'The AI assistant can only provide support for academic concerns (exams, quizzes, assignments, attendance), welfare issues (counseling, mental health, bullying, personal matters), or financial difficulties (tuition, fees, scholarships, budget). Please submit a ticket with a description related to one of these categories.';
      improvementPlan = 'Not applicable.';
      nextSteps = 'Please resubmit your concern with a description related to academics, welfare, or financial issues.';
      additionalSupport = 'Contact school administration for concerns outside these categories.';
    }

    return '''
Understanding
$understanding

Response
$response

Improvement Plan
$improvementPlan

Next Steps
$nextSteps

Additional Support
$additionalSupport
''';
  }
}

