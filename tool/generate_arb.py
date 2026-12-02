# -*- coding: utf-8 -*-
"""Regenerates the three ARB files from one master table.

The app ships English, Nepali and Hindi. Hand-editing three JSON files in
lockstep is how they drift, so the copy lives here once — English, Nepali
and Hindi side by side — and this script writes the ARB files from it.

A key that is missing from any locale is a build error in `flutter gen-l10n`,
so the three files can never fall out of step.

    python tool/generate_arb.py
"""

import io
import json
import os
import re

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
L10N = os.path.join(BASE, "lib", "l10n")

# key: (english, nepali, hindi, [placeholders])
T = {}


def add(key, en, ne, hi, placeholders=None):
    assert key not in T, "duplicate key: %s" % key
    T[key] = (en, ne, hi, placeholders or [])


def _declared(value):
    """The placeholder names a message uses, e.g. `{count}` -> `count`."""
    return set(re.findall(r"\{(\w+)", value))


def validate():
    """Every placeholder in a message must be declared, in all three locales.

    A message with `{query}` but no placeholder metadata generates a getter
    with no argument, and the call site then has nothing to pass — the
    rewrite cannot complete and the string stays English. Catching it here
    means the mistake is a build-time error rather than a silently
    untranslated screen.
    """
    problems = []
    for key, (en, ne, hi, placeholders) in T.items():
        declared = set(placeholders)
        for locale, value in (("en", en), ("ne", ne), ("hi", hi)):
            used = _declared(value)
            missing = used - declared
            extra = declared - used
            if missing:
                problems.append(
                    "%s [%s]: uses %s but declares %s"
                    % (key, locale, sorted(missing), sorted(declared))
                )
            if extra:
                problems.append(
                    "%s [%s]: declares %s but does not use %s"
                    % (key, locale, sorted(extra), sorted(used))
                )
    if problems:
        raise SystemExit(
            "placeholder declarations do not match the messages:\n  "
            + "\n  ".join(problems)
        )


# ── existing keys ────────────────────────────────────────────────────────────
add("appTitle", "LoveMCQ", "LoveMCQ", "LoveMCQ")
add("signIn", "Sign in", "साइन इन गर्नुहोस्", "साइन इन करें")
add("register", "Register", "दर्ता गर्नुहोस्", "रजिस्टर करें")
add("quiz", "Quiz", "क्विज़", "क्विज़")
add("practice", "Practice", "अभ्यास", "अभ्यास")
add("calculators", "Calculators", "क्यालकुलेटर", "कैलकुलेटर")
add("tools", "Tools", "उपकरण", "उपकरण")
add("courses", "Courses", "कोर्स", "कोर्स")
add("continueAsGuest", "Continue as guest", "अतिथिको रूपमा जारी राख्नुहोस्", "अतिथि के रूप में जारी रखें")
add("backend", "Backend", "ब्याकइन्ड", "बैकएंड")
add("env", "Env", "वातावरण", "एनवी")
add("home", "Home", "गृहपृष्ठ", "होम")
add("profile", "Profile", "प्रोफाइल", "प्रोफ़ाइल")
add("settings", "Settings", "सेटिङ", "सेटिंग")
add("offline", "Offline", "अफलाइन", "ऑफ़लाइन")
add("retry", "Retry", "फेरि प्रयास", "फिर से प्रयास करें")
add("error", "Something went wrong", "केही गडबड भयो", "कुछ गड़बड़ हो गई")
add("streakDays", "Streak: {days} days", "स्ट्रिक: {days} दिन", "स्ट्रीक: {days} दिन", ["days"])
add("coinsBalance", "{count} coins", "{count} क्विन", "{count} कॉइन", ["count"])
add("appLocked", "LoveMCQ is locked", "LoveMCQ लक छ", "LoveMCQ लॉक है")
add("unlock", "Unlock", "खोल्नुहोस्", "खोलें")
add("unlockCivilCal", "Unlock LoveMCQ", "LoveMCQ खोल्नुहोस्", "LoveMCQ खोलें")

# ── shared ───────────────────────────────────────────────────────────────────
add("commonCancel", "Cancel", "रद्द गर्नुहोस्", "रद्द करें")
add("commonSave", "Save", "सुरक्षित गर्नुहोस्", "सहेजें")
add("commonClose", "Close", "बन्द गर्नुहोस्", "बंद करें")
add("commonGoBack", "Go Back", "पछाडि जानुहोस्", "वापस जाएं")
add("commonStay", "Stay", "यहै रहनुहोस्", "यहीं रहें")
add("commonExit", "Exit", "बाहिर निस्कनुहोस्", "बाहर निकलें")
add("commonEmail", "Email", "इमेल", "ईमेल")
add("commonPassword", "Password", "पासवर्ड", "पासवर्ड")
add("commonContinueWithGoogle", "Continue with Google", "Google सँग जारी राख्नुहोस्", "Google के साथ जारी रखें")
add("commonContinueWithApple", "Continue with Apple", "Apple सँग जारी राख्नुहोस्", "Apple के साथ जारी रखें")
add("commonOr", "or", "वा", "या")
add("commonSkip", "Skip", "छोड्नुहोस्", "छोड़ें")
add("commonCheckAgain", "Check again", "फेरि जाँच्नुहोस्", "फिर से जांचें")
add("commonContactSupport", "Contact support", "सहायता सम्पर्क गर्नुहोस्", "सहायता से संपर्क करें")
add("commonShareResult", "Share Result", "नतिजा साझेदार गर्नुहोस्", "परिणाम साझा करें")
add("commonPoints", "{count} pts", "{count} अंक", "{count} अंक", ["count"])
add("commonPercent", "{value}%", "{value}%", "{value}%", ["value"])
add("commonXpGained", "+{amount} XP", "+{amount} XP", "+{amount} XP", ["amount"])

# ── auth ─────────────────────────────────────────────────────────────────────
add("authWelcomeBackTitle", "Welcome back", "पुनः स्वागत छ", "फिर से स्वागत है")
add(
    "authWelcomeBackSubtitle",
    "Sign in to access your quizzes, formulas, and ranking",
    "आफ्ना क्विज़, सूत्र र अंक हेर्न साइन इन गर्नुहोस्",
    "अपने क्विज़, सूत्र और रैंक देखने के लिए साइन इन करें",
)
add("authForgotPasswordTitle", "Forgot Password?", "पासवर्ड बिर्सनुभयो?", "पासवर्ड भूल गए?")
add(
    "authForgotPasswordSubtitle",
    "Enter your registered email and we will send you instructions to reset your password.",
    "तपाईंको दर्ता गरिएको इमेल लेख्नुहोस्, हामी पासवर्ड रिसेट गर्ने निर्देश पठाउनेछौं।",
    "अपना पंजीकृत ईमेल दर्ज करें, हम आपको पासवर्ड रीसेट करने के निर्देश भेजेंगे।",
)
add("authEmailAddressLabel", "Email Address", "इमेल ठेगाना", "ईमेल पता")
add("authSendResetLink", "Send Reset Link", "रिसेट लिंक पठाउनुहोस्", "रीसेट लिंक भेजें")
add("authCheckEmailTitle", "Check your email", "आफ्नो इमेल हेर्नुहोस्", "अपना ईमेल देखें")
add(
    "authCheckEmailBody",
    "If an account exists with {email}, you will receive a password reset link shortly.",
    "{email} सँग खाता भए छुट्टै पासवर्ड रिसेट लिंक पठाइनेछौं।",
    "यदि {email} के साथ खाता मौजूद है, तो हम जल्द ही पासवर्ड रीसेट लिंक भेजेंगे।",
    ["email"],
)
add("authReturnToLogin", "Return to Login", "लगइनमा फर्कनुहोस्", "लॉगिन पर लौटें")
add("authJoinTitle", "Join LoveMCQ", "LoveMCQ मा सामेल हुनुहोस्", "LoveMCQ से जुड़ें")
add(
    "authJoinSubtitle",
    "Your companion for engineering exams and calculations",
    "इन्जिनियरिङ परीक्षा र गणितका लागि तपाईंको साथी",
    "इंजीनियरिंग परीक्षा और गणना के लिए आपका साथी",
)
add("authFullNameLabel", "Full Name", "पूरा नाम", "पूरा नाम")
add("authConfirmPasswordLabel", "Confirm Password", "पासवर्ड पुष्टि गर्नुहोस्", "पासवर्ड की पुष्टि करें")
add("authCreateAccount", "Create Account", "खाता खोल्नुहोस्", "खाता बनाएं")
add("authAlreadyHaveAccount", "Already have an account?", "पहिले नै खाता छ?", "पहले से खाता है?")
add("authNoAccount", "Don't have an account?", "खाता छैन?", "खाता नहीं है?")
add("authSetNewPasswordTitle", "Set a new password", "नयाँ पासवर्ड राख्नुहोस्", "नया पासवर्ड रखें")
add("authResetTitle", "Choose a new password", "नयाँ पासवर्ड छान्नुहोस्", "नया पासवर्ड चुनें")
add(
    "authResetSubtitle",
    "You will be signed out everywhere, including this device.",
    "तपाईं सबै यन्त्रमा, यस यन्त्रमा पनि, साइन आउट हुनुहुनेछ।",
    "आप हर जगह, इस डिवाइस सहित, साइन आउट हो जाएंगे।",
)
add(
    "authResetMissingToken",
    "This link is missing its reset token. Open the link from your email, or request a new one.",
    "यो लिंकमा रिसेट टोकन छैन। इमेलबाट पठाइएको लिंक खोल्नुहोस्, वा नयाँ लिंक माग्नुहोस्।",
    "इस लिंक में रीसेट टोकन नहीं है। ईमेल से भेजा गया लिंक खोलें, या नया लिंक मांगें।",
)
add("authRequestNewLink", "Request a new link", "नयाँ लिंक माग्नुहोस्", "नया लिंक मांगें")
add("authRequestNewLinkInstead", "Request a new link instead", "त्यसैले नयाँ लिंक माग्नुहोस्", "इसके बजाय नया लिंक मांगें")
add("authNewPasswordLabel", "New password", "नयाँ पासवर्ड", "नया पासवर्ड")
add("authConfirmNewPasswordLabel", "Confirm new password", "नयाँ पासवर्ड पुष्टि गर्नुहोस्", "नए पासवर्ड की पुष्टि करें")
add("authMinChars", "At least {count} characters", "कम्तीमा {count} अक्षर", "कम से कम {count} अक्षर", ["count"])
add("authVerifyEmailBanner", "Verify your email to unlock every feature.", "सबै सुविधा खोल्न आफ्नो इमेल प्रमाणित गर्नुहोस्।", "सभी सुविधाएं खोलने के लिए अपना ईमेल सत्यापित करें।")
add("authRegistrationVerifyNotice", "Account created. Check your email and verify it before signing in.", "खाता बन्यो। साइन इन गर्नुअघि आफ्नो इमेल जाँचेर प्रमाणित गर्नुहोस्।", "खाता बन गया। साइन इन करने से पहले अपना ईमेल जांचकर सत्यापित करें।")
add("authSplashTagline", "BiSaaS Engineering Learning Ecosystem", "बिसास इन्जिनियरिङ लर्निङ इकोसिस्टम", "बिसास इंजीनियरिंग लर्निंग इकोसिस्टम")
add("authInvalidEmail", "Enter a valid email", "मान्य इमेल लेख्नुहोस्", "मान्य ईमेल दर्ज करें")
add("onboardingStepOf", "Step {current} of {total}", "चरण {current} / {total}", "चरण {current} / {total}", ["current", "total"])
add("onboardingTargetExamTitle", "Study Field", "अध्ययन क्षेत्र", "अध्ययन क्षेत्र")
add(
    "onboardingTargetExamBody",
    "Choose the field you want to study.",
    "तपाईंले अध्ययन गर्न चाहेको क्षेत्र छान्नुहोस्।",
    "अपने अध्ययन का क्षेत्र चुनें।",
)
add("onboardingDailyGoalTitle", "Daily Practice Goal", "दैनिक अभ्यासको लक्ष्य", "दैनिक अभ्यास का लक्ष्य")
add(
    "onboardingDailyGoalBody",
    "How much time would you like to dedicate each day? You can change this anytime.",
    "तपाईं दैनिक कति समय दिन चाहनुहुन्छ? जुनसुकै बेला परिवर्तन गर्न सकिन्छ।",
    "आप रोज़ाना कितना समय देना चाहेंगे? आप कभी भी बदल सकते हैं।",
)
add("onboardingMinutesPerDay", "{minutes} mins / day — {label}", "दिनमा {minutes} मिनेट — {label}", "{minutes} मिनट / दिन — {label}", ["minutes", "label"])
add("onboardingCurrentLevelTitle", "Your Current Level", "तपाईंको हालको तह", "आपका वर्तमान स्तर")
add(
    "onboardingCurrentLevelBody",
    "Sets where your streak and revision queue start from.",
    "तपाईंको स्ट्रिक र दोहोराइ कतामा सुरु हुन्छ तो तोक्न्छ।",
    "यह तय करता है कि आपकी स्ट्रीक और दोहराव कहाँ से शुरू होगी।",
)

# ── quiz ─────────────────────────────────────────────────────────────────────
add("quizHomeTitle", "Practice & Quiz", "अभ्यास र क्विज़", "अभ्यास और क्विज़")
add("quizHomeLoadError", "Could not load quiz", "क्विज़ लोड गर्न सकिएन", "क्विज़ लोड नहीं हो सका")
add("quizHomeEmptyTitle", "No quizzes yet", "अहिलेसम्म कुनै क्विज़ छैन", "अभी तक कोई क्विज़ नहीं")
add(
    "quizHomeEmptyBody",
    "Question sets for your exam are being prepared. Check back soon.",
    "तपाईंको परीक्षाका प्रश्न संग्रह तयार हुँदैछ। छिट्टै फेरि जाँच्नुहोस्।",
    "आपकी परीक्षा के प्रश्न तैयार किए जा रहे हैं। जल्द ही फिर देखें।",
)
add("quizPlayWorlds", "Play Worlds", "वर्ल्डहरू खेल्नुहोस्", "वर्ल्ड खेलें")
add("quizPlayWorldsSubtitle", "Chapters, levels and bosses — earn stars as you go", "अध्याय, तह र बड — अघि बढ्दै स्टार कमाउनुहोस्", "अध्याय, स्तर और बॉस — आगे बढ़ते सितारे कमाएं")
add("quizPracticeDrill", "Practice drill", "अभ्यास ड्रिल", "अभ्यास ड्रिल")
add(
    "quizPracticeDrillSubtitle",
    "Drill your bookmarks and weak topics — untimed, no rank effect",
    "आफ्ना बुकमार्क र कमजोर विषय दोहोराउनुहोस् — समयसीमा छैन, अंकमा असर छैन",
    "अपने बुकमार्क और कमजोर विषय दोहराएं — समय-सीमित नहीं, रैंक पर असर नहीं",
)
# ── quiz spaced-repetition review queue ──────────────────────────────────────
# The quiz queue (/quiz/reviews/*) is a different surface from the learning
# atom queue; its copy stays separate even where the words coincide.
add("quizSrsReviewsDueTitle", "Reviews Due", "दोहोराइ बाँकी", "दोहराव बाकी")
# Compact home entry tile for the learner-read review queue, not the SRS
# banner above: the tile opens /quiz/review/due (attempt answer review).
add("quizReviewDue", "Review due", "बाँकी दोहोराइ हेर्नुहोस्", "बाकी दोहराव देखें")
add(
    "quizSrsHomeSubtitle",
    "Repeat the questions and words you are about to forget",
    "तपाईंले बिर्सिन लागेका प्रश्न र शब्दहरू दोहोराउनुहोस्",
    "जिन प्रश्नों और शब्दों को आप भूलने वाले हैं उन्हें दोहराएं",
)
add("quizSrsRefresh", "Refresh reviews", "दोहोराइ ताजा गर्नुहोस्", "दोहराव ताज़ा करें")
add("quizSrsNoReviewsDue", "No reviews due", "कुनै दोहोराइ बाँकी छैन", "कोई दोहराव बाकी नहीं")
add(
    "quizSrsAllCaughtUp",
    "You are all caught up — new review cards appear after you practise.",
    "तपाईं सबै सकिसक्नुभयो — अभ्यास गरेपछि नयाँ दोहोराइ कार्ड देखिनेछन्।",
    "आप सब पूरा कर चुके हैं — अभ्यास के बाद नए दोहराव कार्ड दिखेंगे।",
)
add("quizSrsCardKindQuestion", "Question card", "प्रश्न कार्ड", "प्रश्न कार्ड")
add("quizSrsCardKindWord", "Word card", "शब्द कार्ड", "शब्द कार्ड")
add("quizSrsUntitledCard", "Review card #{id}", "दोहोराइ कार्ड #{id}", "दोहराव कार्ड #{id}", ["id"])
add(
    "quizSrsDueMeta",
    "{days} days overdue · {reps} reviews · {interval}-day interval",
    "{days} दिन ढिलो · {reps} दोहोराइ · {interval} दिनको अन्तराल",
    "{days} दिन देरी · {reps} दोहराव · {interval} दिन का अंतराल",
    ["days", "reps", "interval"],
)
add("quizSrsDueDate", "Due {date}", "{date} सम्म", "{date} तक", ["date"])
add("quizSrsDefinition", "Definition: {text}", "परिभाषा: {text}", "परिभाषा: {text}", ["text"])
add("quizSrsExample", "Example: {text}", "उदाहरण: {text}", "उदाहरण: {text}", ["text"])
add("quizSrsGradeAgain", "Again", "फेरि", "फिर")
add("quizSrsGradeHard", "Hard", "गाह्रो", "कठिन")
add("quizSrsGradeGood", "Good", "राम्रो", "अच्छा")
add("quizSrsGradeEasy", "Easy", "सजिलो", "आसान")
add(
    "quizSrsGradingNote",
    "Your grade is stored safely; the next due date is calculated on the server.",
    "तपाईंको अंक सुरक्षित रूपमा दर्ता हुन्छ; अर्को मिति सर्भरले निकाल्छ।",
    "आपका अंक सुरक्षित रूप से दर्ज होते हैं; अगली तिथि सर्वर तय करता है।",
)
add("quizSrsGradedNextDue", "Graded {quality} · next due {date}", "अंक {quality} · अर्को {date}", "अंक {quality} · अगली {date}", ["quality", "date"])
add("quizSrsUnknownDate", "not scheduled yet", "अहिले तोकिएको छैन", "अभी निर्धारित नहीं")
add("quizIntroDetailsTitle", "Quiz Details", "क्विज़को विवरण", "क्विज़ का विवरण")
add("quizIntroLoadFailed", "Failed to load quiz: {reason}", "क्विज़ लोड गर्न सकिएन: {reason}", "क्विज़ लोड नहीं हो सका: {reason}", ["reason"])
add("quizIntroQuestions", "Questions", "प्रश्नहरू", "प्रश्न")
add("quizIntroMinutes", "min", "मिनेट", "मिनट")
add("quizIntroStart", "Start Quiz", "क्विज़ सुरु गर्नुहोस्", "क्विज़ शुरू करें")
add("quizIntroHowItWorks", "How it works", "यसरी काम गर्छ", "यह कैसे काम करता है")
add("quizAttemptLoadError", "Could not load quiz", "क्विज़ लोड गर्न सकिएन", "क्विज़ लोड नहीं हो सका")
add(
    "quizAttemptOfflineNotice",
    "Offline practice — not official. XP/coins will reconcile when back online.",
    "अफलाइन अभ्यास — आधिकारिक होइन। इन्टरनेट फर्केपछि XP/क्विन मिलाइनेछन्।",
    "ऑफ़लाइन अभ्यास — आधिकारिक नहीं। इंटरनेट लौटने पर XP/कॉइन मिला दिए जाएंगे।",
)
add(
    "quizAttemptUnsupportedEffect",
    "{effect} used — the server returned an effect this app cannot show yet.",
    "{effect} प्रयोग भयो — सर्भरले यस्तो इफेक्ट फर्कायो जुन यो एपले अहिले देखाउन सक्दैन।",
    "{effect} उपयोग हुआ — सर्वर ने ऐसा इफ़ेक्ट लौटाया जिसे यह ऐप अभी नहीं दिखा सकता।",
    ["effect"],
)
add("quizAttemptCombo", "×{count} Combo!", "×{count} कम्बो!", "×{count} कॉम्बो!", ["count"])
add("quizAttemptHint", "Hint", "संकेत", "संकेत")
add("quizHintLoadFailed", "Could not load a hint. Please try again.", "संकেত लोड गर्न सकिएन। कृपया फेरि प्रयास गर्नुहोस्।", "संकेत लोड नहीं हो सका। कृपया फिर से प्रयास करें।")
add("quizQuestionTrue", "True", "सत्य", "सत्य")
add("quizQuestionFalse", "False", "असत्य", "असत्य")
add("quizQuestionYourAnswer", "Your answer", "तपाईंको उत्तर", "आपका उत्तर")
add("quizQuestionTypeAnswer", "Type your answer", "आफ्नो उत्तर टाइप गर्नुहोस्", "अपना उत्तर टाइप करें")
add("quizQuestionBlankNumber", "Blank {number}", "खाली ठाउँ {number}", "रिक्त स्थान {number}", ["number"])
add("quizQuestionSubmitAnswer", "Submit answer", "उत्तर पेश गर्नुहोस्", "उत्तर जमा करें")
add(
    "quizQuestionUnsupportedType",
    "This question type ({type}) cannot be displayed in this app version.",
    "यो प्रश्न प्रकार ({type}) यो एप संस्करणमा देखाउन सकिँदैन।",
    "इस प्रश्न प्रकार ({type}) को इस ऐप संस्करण में दिखाया नहीं जा सकता।",
    ["type"],
)
add("quizAttemptExitTitle", "Exit Quiz?", "क्विज़बाट निस्कने?", "क्विज़ से बाहर निकलें?")
add(
    "quizAttemptExitBody",
    "Your current progress will be lost. Are you sure you want to exit?",
    "तपाईंको हालको प्रगति हराउनेछ। निस्कनेमा पक्का हुनुहुन्छ?",
    "आपकी अभी की प्रगति चली जाएगी। क्या आप वाकई बाहर निकलना चाहते हैं?",
)
add("quizResultTitle", "Quiz Complete!", "क्विज़ पूरा भयो!", "क्विज़ पूरा हुआ!")
add("quizResultAccuracy", "Accuracy", "शुद्धता", "शुद्धता")
add("quizResultCorrectOf", "{correct} of {total} correct", "{total} मध्ये {correct} सही", "{total} में से {correct} सही", ["correct", "total"])
add("quizResultCorrect", "Correct", "सही", "सही")
add("quizResultXpEarned", "XP Earned", "कमाइएको XP", "अर्जित XP")
add("quizResultCoins", "Coins", "क्विन", "कॉइन")
add("quizResultAnswerReview", "Answer Review", "उत्तर पुनरावलोकन", "उत्तर समीक्षा")
add("quizResultBackToHome", "Back to Home", "गृहपृष्ठमा फर्कनुहोस्", "होम पर लौटें")
add("quizResultReviewAll", "Review All Answers", "सबै उत्तर हेर्नुहोस्", "सभी उत्तर देखें")
add("quizResultMorePractice", "More Practice", "थप अभ्यास", "और अभ्यास")
add("quizResultShareFailed", "Share unavailable: {reason}", "साझेदारी उपलब्ध छैन: {reason}", "साझा करना उपलब्ध नहीं: {reason}", ["reason"])
add("quizReviewTitle", "Review Answers", "उत्तरहरू हेर्नुहोस्", "उत्तर देखें")
add("quizReviewLoadFailed", "Failed to load review: {reason}", "पुनरावलोकन लोड गर्न सकिएन: {reason}", "समीक्षा लोड नहीं हो सकी: {reason}", ["reason"])
add("quizReviewEmpty", "No answers to review", "हेर्नुपर्ने कुनै उत्तर छैन", "देखने के लिए कोई उत्तर नहीं")
add("quizReviewYourAnswer", "Your answer", "तपाईंको उत्तर", "आपका उत्तर")
add("quizReviewNotAnswered", "Not answered", "उत्तर दिइएको छैन", "उत्तर नहीं दिया गया")
add("quizReviewQuestionNumber", "Q{number}", "प्रश्न {number}", "प्रश्न {number}", ["number"])
add("quizExplanation", "Explanation", "व्याख्या", "व्याख्या")
# ── question report (POST /quiz/questions/{question}/reports) ──────────────
add("quizReportAction", "Report question", "प्रश्न रिपोर्ट गर्नुहोस्", "प्रश्न रिपोर्ट करें")
add("quizReportTitle", "Report this question", "यो प्रश्न रिपोर्ट गर्नुहोस्", "इस प्रश्न की रिपोर्ट करें")
add("quizReportCategory", "Reason", "कारण", "कारण")
add("quizReportDescription", "What is wrong?", "के गलत छ?", "क्या गलत है?")
add("quizReportDescriptionHint", "Describe the problem in at least 20 characters.", "समस्या कम्तिमा २० अक्षरमा वर्णन गर्नुहोस्।", "समस्या कम से कम २० अक्षरों में बताएं।")
add("quizReportCorrection", "Suggested correction (optional)", "सुझावित सुधार (वैकल्पिक)", "सुझावित सुधार (वैकल्पिक)")
add("quizReportSubmit", "Submit report", "रिपोर्ट पेश गर्नुहोस्", "रिपोर्ट सबमिट करें")
add("quizReportInvalid", "Choose a reason and describe the problem in at least 20 characters.", "कारण छान्नुहोस् र समस्या कम्तिमा २० अक्षरमा वर्णन गर्नुहोस्।", "कारण चुनें और समस्या कम से कम २० अक्षरों में बताएं।")
add("quizReportSubmitted", "Report submitted for review.", "समीक्षाको लागि रिपोर्ट पेश गरियो।", "समीक्षा के लिए रिपोर्ट सबमिट हो गई।")
add("quizReportUpdated", "Your existing report was updated.", "तपाईंको पहिलेको रिपोर्ट अद्यावधिक गरियो।", "आपकी पिछली रिपोर्ट अपडेट हो गई।")
add("quizReportSent", "Report sent", "रिपोर्ट पेश भयो", "रिपोर्ट सबमिट हो गई")
add("quizReportFailed", "Report failed: {reason}", "रिपोर्ट पेश गर्न सकिएन: {reason}", "रिपोर्ट सबमिट नहीं हो सकी: {reason}", ["reason"])
add("quizReportIncorrectAnswer", "Incorrect answer", "गलत उत्तर", "गलत उत्तर")
add("quizReportUnclearQuestion", "Unclear question", "अस्पष्ट प्रश्न", "अस्पष्ट प्रश्न")
add("quizReportTypoGrammar", "Typo / grammar", "टाइपो / व्याकरण", "टाइपो / व्याकरण")
add("quizReportInappropriate", "Inappropriate", "अनुपयुक्त", "अनुपयुक्त")
add("quizReportDuplicate", "Duplicate", "डुप्लिकेट", "डुप्लिकेट")
add("quizReportOutdated", "Outdated", "पुरानो", "पुराना")
add("quizReportOther", "Other", "अन्य", "अन्य")
add("quizFunnelTryItOut", "Try it out", "आजमाएर हेर्नुहोस्", "आजमाकर देखें")
add("quizFunnelSampleTitle", "Sample questions", "नमुना प्रश्नहरू", "नमूना प्रश्न")
add("quizFunnelShown", "{count} shown", "{count} देखाइएको", "{count} दिखाए गए", ["count"])
add("quizFunnelEmptyTitle", "No sample questions yet", "अहिलेसम्म कुनै नमुना प्रश्न छैन", "अभी तक कोई नमूना प्रश्न नहीं")
add(
    "quizFunnelEmptyBody",
    "The catalogue has no public questions published right now. Sign up and you will see everything.",
    "अहिले सङ्ग्रहमा सार्वजनिक प्रश्न छैनन्। खाता खोल्नुहोस्, सबै कुरा देख्नुहुन्छ।",
    "इस समय कैटलॉग में कोई सार्वजनिक प्रश्न नहीं है। साइन अप करें, आप सब कुछ देखेंगे।",
)
add("quizFunnelCreateAccount", "Create a free account to play", "खेल्न निःशुल्क खाता खोल्नुहोस्", "खेलने के लिए मुफ़्त खाता बनाएं")
add("quizFunnelPlayGraded", "Play a graded quiz", "मूल्याङ्कनसहितको क्विज़ खेल्नुहोस्", "अंक वाला क्विज़ खेलें")
add("quizFunnelPracticeNote", "Practice mode never affects rank, XP or streak.", "अभ्यास मोडले अंक, XP वा स्ट्रिकलाई कहिल्यै असर गर्दैन।", "अभ्यास मोड कभी रैंक, XP या स्ट्रीक को प्रभावित नहीं करता।")
add("quizOfflinePractice", "Offline Practice — {subject}", "अफलाइन अभ्यास — {subject}", "ऑफ़लाइन अभ्यास — {subject}", ["subject"])
add("quizFinishFailed", "Could not finish the quiz. Please try again.", "क्विज़ समाप्त गर्न सकिएन। कृपया फेरि प्रयास गर्नुहोस्।", "क्विज़ पूरा नहीं हो सका। कृपया फिर से कोशिश करें।")
add("quizCountUnavailable", "Count unavailable", "संख्या उपलब्ध छैन", "संख्या उपलब्ध नहीं")

# ── calculator ───────────────────────────────────────────────────────────────
add("calcBrowserEmpty", "No calculators published", "कुनै क्यालकुलेटर प्रकाशित छैन", "कोई कैलकुलेटर प्रकाशित नहीं")
add("calcBrowserCount", "{count} calculators • {domains} domains", "{count} क्यालकुलेटर • {domains} क्षेत्र", "{count} कैलकुलेटर • {domains} क्षेत्र", ["count", "domains"])
add("calcBrowserLoadError", "Could not load calculators", "क्यालकुलेटर लोड गर्न सकिएन", "कैलकुलेटर लोड नहीं हो सके")
add("calcShareFailed", "Could not share this result: {reason}", "यो नतिजा साझेदार गर्न सकिएन: {reason}", "यह परिणाम साझा नहीं हो सका: {reason}", ["reason"])
add("calcNoInputNamed", "No input named \"{name}\" on this calculator", "यस क्यालकुलेटरमा \"{name}\" नामको इनपुट छैन", "इस कैलकुलेटर में \"{name}\" नाम का इनपुट नहीं है", ["name"])
add("calcAddInput", "Add at least one input", "कम्तीमा एउटा इनपुट थप्नुहोस्", "कम से कम एक इनपुट जोड़ें")
add("calcInputsLabel", "Inputs · {label}", "इनपुट · {label}", "इनपुट · {label}", ["label"])
add("calcInputsLegacy", "Inputs (legacy)", "इनपुट (पुरानो)", "इनपुट (पुराना)")
add("calcKeyLabel", "key", "कुञ्जी", "कुंजी")
add("calcKeyExample", "e.g. length", "जस्तै: लम्बाइ", "जैसे: लंबाई")
add("calcValueLabel", "value", "मान", "मान")
add("calcValueExample", "e.g. 12.5", "जस्तै: 12.5", "जैसे: 12.5")
add("calcAssistantTitle", "Ask the assistant", "सहायकलाई सोध्नुहोस्", "सहायक से पूछें")
add("calcAssistantExample", "e.g. a 3 m wide, 4 m deep slab for a 25 MPa mix", "जस्तै: २५ MPa मिक्सका लागि ३ म चौडाइ, ४ म गहराइको स्ल्याब", "जैसे: 25 MPa मिक्स के लिए 3 मीटर चौड़ा, 4 मीटर गहरा स्लैब")
add("calcAssistantSuggested", "Suggested values", "सुझाव दिइएका मान", "सुझाए गए मान")
add("calcAssistantAlso", "You could also ask", "तपाईं यो पनि सोध्न सक्नुहुन्छ", "आप यह भी पूछ सकते हैं")
add("calcHistoryTitle", "{subject} · history", "{subject} · इतिहास", "{subject} · इतिहास", ["subject"])
add("calcHistoryEmpty", "No saved calculations yet", "अहिलेसम्म कुनै गणित सुरक्षित गरिएको छैन", "अभी तक कोई गणना सहेजी नहीं गई")
add("calcStepByStep", "Step-by-step", "चरणबद्ध", "चरणबद्ध")
add("calcShareResult", "Share result", "नतिजा साझेदार गर्नुहोस्", "परिणाम साझा करें")
add("calcPracticeRelated", "Practice related questions", "सम्बन्धित प्रश्न अभ्यास गर्नुहोस्", "संबंधित प्रश्न अभ्यास करें")
add("calcViewHistory", "View history", "इतिहास हेर्नुहोस्", "इतिहास देखें")
add(
    "calcNoSchema",
    "Server did not return a field schema. Falling back to generic key/value editor.",
    "सर्भरले फाँटको स्किमा दिएन। सामान्य कुञ्जी/मान सम्पादकमा प्रयोग गरिन्छ।",
    "सर्वर ने फ़ील्ड स्कीमा नहीं दी। सामान्य कुंजी/मान संपादक पर वापस जा रहे हैं।",
)
add("calcAddField", "Add field", "फाँट थप्नुहोस्", "फ़ील्ड जोड़ें")
add("calcValidationFailed", "Validation failed", "मान्यता जाँच असफल", "मान्यता जांच विफल")
add("calcCalculationFailed", "Calculation failed", "गणना असफल", "गणना विफल")
add("calcInputsCount", "inputs: {count}", "इनपुट: {count}", "इनपुट: {count}", ["count"])
add("calcAsk", "Ask", "सोध्नुहोस्", "पूछें")
add("calcApply", "Apply", "प्रयोग गर्नुहोस्", "लागू करें")
add(
    "calcAssistantDisclaimer",
    "The assistant suggests; you decide. Calculations are always performed by the server.",
    "सहायकले सुझाव दिन्छ, निर्णय तपाईंको। गणित सधैँ सर्भरले गर्छ।",
    "सहायक सुझाव देता है, निर्णय आपका है। गणना हमेशा सर्वर करता है।",
)

# ── home ─────────────────────────────────────────────────────────────────────
add("homeGreeting", "Hi, {name} 👋", "नमस्ते, {name} 👋", "नमस्ते, {name} 👋", ["name"])
add("homeLevel", "Level {level} • {xp} XP", "तह {level} • {xp} XP", "स्तर {level} • {xp} XP", ["level", "xp"])
add("homeDaily", "Daily", "दैनिक", "दैनिक")
add("homeBattle", "Battle", "ब्याटल", "बैटल")
add("homeBrowse", "Browse", "हेर्नुहोस्", "ब्राउज़ करें")
add("homeExplore", "Explore", "घुम्नुहोस्", "एक्सप्लोर करें")
add("homeCurrentCourse", "CURRENT COURSE", "हालको कोर्स", "वर्तमान कोर्स")
add("homePercentDone", "{percent}% Done", "{percent}% पूरा", "{percent}% पूरा", ["percent"])
add("homeMissionsUnavailable", "Missions unavailable", "मिसन उपलब्ध छैन", "मिशन उपलब्ध नहीं")
add("homeWorldsLoadError", "Could not load your worlds", "तपाईंका वर्ल्ड लोड गर्न सकिएन", "आपके वर्ल्ड लोड नहीं हो सके")
add("homeWorldsEmpty", "No worlds published yet — browse topics to keep practising.", "अहिलेसम्म कुनै वर्ल्ड प्रकाशित छैन — अभ्यास जारी राख्न विषय हेर्नुहोस्।", "अभी तक कोई वर्ल्ड प्रकाशित नहीं — अभ्यास जारी रखने के लिए विषय देखें।")
add("homeYourWorlds", "Your worlds", "तपाईंका वर्ल्ड", "आपके वर्ल्ड")
add("homeStars", "{earned} / {total} ⭐", "{earned} / {total} ⭐", "{earned} / {total} ⭐", ["earned", "total"])
add("homeContinue", "Continue: {title}", "जारी राख्नुहोस्: {title}", "जारी रखें: {title}", ["title"])
add("homeDashboardLoadError", "Could not load your dashboard", "तपाईंको ड्यासबोर्ड लोड गर्न सकिएन", "आपका डैशबोर्ड लोड नहीं हो सका")
add(
    "homeDashboardEmpty",
    "Nothing is shown rather than guessing. Pull to refresh, or retry below.",
    "अनुमान गर्नुको सट्टा केही देखाइएको छैन। तान्नुहोस्, वा तल फेरि प्रयास गर्नुहोस्।",
    "अनुमान लगाने के बजाय कुछ नहीं दिखाया गया। खींचें, या नीचे फिर से प्रयास करें।",
)
add(
    "homeDashboardUnreachable",
    "Could not reach the server, so the dashboard cannot be shown.",
    "सर्भरसम्म पुग्न सकिएन, त्यसैले ड्यासबोर्ड देखाउन सकिएन।",
    "सर्वर तक नहीं पहुँच सके, इसलिए डैशबोर्ड नहीं दिखाया जा सका।",
)

# ── consent ──────────────────────────────────────────────────────────────────
add("consentTitle", "Privacy choices", "गोपनीयता विकल्प", "गोपनीयता विकल्प")
add(
    "consentIntro",
    "Your account and quiz progress are stored on our servers so you can sign in on any device. To make that work and to keep the app stable we also send a device identifier, a push-notification token, crash reports and a device security check. With your permission we also send anonymous usage events. You can change this at any time in Settings → Privacy.",
    "तपाईंको खाता र क्विज़को प्रगति हाम्रो सर्भरमा राखिन्छ, जसले तपाईं जुनसुकै यन्त्रमा साइन इन गर्न सक्नुहुन्छ। यसले काम गर्न र एप स्थिर रहनका लागि हामी यन्त्र पहिचान, पुश सूचना टोकन, क्र्यास रिपोर्ट र यन्त्र सुरक्षा जाँच पनि पठाउँछौं। तपाईंको अनुमति भए हामी प्रयोग सम्बन्धी घटना पनि पठाउँछौं। सेटिङ → गोपनीयता मा गएर जुनसुकै बेला परिवर्तन गर्न सकिन्छ।",
    "आपके खाते और क्विज़ की प्रगति हमारे सर्वर पर रखी जाती है, ताकि आप किसी भी डिवाइस में साइन इन कर सकें। इसके काम करने और ऐप को स्थिर रखने के लिए हम डिवाइस पहचान, पुश नोटिफिकेशन टोकन, क्रैश रिपोर्ट और डिवाइस सुरक्षा जाँच भी भेजते हैं। आपकी अनुमति से हम उपयोग घटनाएं भी भेजते हैं। आप सेटिंग → गोपनीयता में जाकर कभी भी इसे बदल सकते हैं।",
)
add("consentNecessary", "Necessary", "आवश्यक", "आवश्यक")
add(
    "consentNecessaryBody",
    "Sign-in and your saved work, your push-notification token, crash reports, and a device security check. Required for the app to work.",
    "साइन इन र तपाईंको सुरक्षित काम, पुश सूचना टोकन, क्र्यास रिपोर्ट र यन्त्र सुरक्षा जाँच। एप चल्नका लागि आवश्यक।",
    "साइन इन और आपका सहेजा काम, आपका पुश नोटिफिकेशन टोकन, क्रैश रिपोर्ट और डिवाइस सुरक्षा जाँच। ऐप चलने के लिए आवश्यक।",
)
add("consentFunctional", "Functional", "कार्यक्षम", "कार्यक्षम")
add(
    "consentFunctionalBody",
    "Remember settings such as your language and filters on this device.",
    "तपाईंको भाषा र फिल्टरजस्ता सेटिङ यस यन्त्रमा सम्झनुहोस्।",
    "आपकी भाषा और फ़िल्टर जैसे सेटिंग इस डिवाइस पर याद रखें।",
)
add("consentAnalytics", "Analytics", "विश्लेषण", "विश्लेषण")
add(
    "consentAnalyticsBody",
    "Usage events that tell us which features are useful. They are tied to a device identifier rather than to your account. No question content is ever included.",
    "प्रयोग सम्बन्धी घटना जुन सुविधाहरू उपयोगी छन् भनी देखाउँछ। तिनीहरू तपाईंको खातासँग होइन, यन्त्र पहिचानसँग जोडिन्छन्। प्रश्नको सामग्री कहिल्यै समावेश हुँदैन।",
    "उपयोग घटनाएं जो बताती हैं कि कौन-सी सुविधाएं उपयोगी हैं। वे आपके खाते से नहीं, डिवाइस पहचान से जुड़ी होती हैं। प्रश्न का सामग्री कभी शामिल नहीं होता।",
)
add("consentMarketing", "Marketing", "प्रचार", "प्रचार")
add(
    "consentMarketingBody",
    "Offers and promotions. Off unless you ask for it.",
    "अफर र प्रचार। तपाईं नभाएसम्म बन्द।",
    "ऑफ़र और प्रचार। जब तक आप न कहें, बंद रहता है।",
)
add("consentRememberedSettings", "Remembered settings", "याद गरिएका सेटिङ", "याद किए गए सेटिंग")
add("consentAnalyticsShort", "Usage events, tied to a device identifier", "प्रयोग सम्बन्धी घटना, यन्त्र पहिचानसँग जोडिएको", "उपयोग घटनाएं, डिवाइस पहचान से जुड़ी")
add("consentOffersPromotions", "Offers and promotions", "अफर र प्रचार", "ऑफ़र और प्रचार")
add("consentSaveChoices", "Save choices", "विकल्प सुरक्षित गर्नुहोस्", "विकल्प सहेजें")
add("consentNecessaryOnly", "Continue with necessary only", "आवश्यक मात्र राखेर जारी राख्नुहोस्", "केवल आवश्यक के साथ जारी रखें")
add("consentLoadError", "Could not load your choices", "तपाईंका विकल्प लोड गर्न सकिएन", "आपके विकल्प लोड नहीं हो सके")
add(
    "consentNecessaryAlwaysOn",
    "Always on. Your account, saved work, push token, crash reports and device security check.",
    "सधैं सक्रिय। तपाईंको खाता, सुरक्षित काम, पुश टोकन, क्र्यास रिपोर्ट र यन्त्र सुरक्षा जाँच।",
    "हमेशा चालू। आपका खाता, सहेजा काम, पुश टोकन, क्रैश रिपोर्ट और डिवाइस सुरक्षा जाँच।",
)
add("consentDataStored", "Data stored about this device", "यस यन्त्रबारे सुरक्षित डाटा", "इस डिवाइस के बारे में सहेजा डेटा")
add("consentDataStoredSubtitle", "View, and erase, the anonymous profile", "अनाम प्रोफाइल हेर्नुहोस् र मेटाउनुहोस्", "अनाम प्रोफ़ाइल देखें और मिटाएं")
add(
    "consentFootnote",
    "Turning off a category stops that collection from that moment. It does not delete data already collected — for that, use the link above or contact privacy@lovemcq.com.",
    "कुनै श्रेणी बन्द गर्दा त्यस संग्रह त्यस क्षणबाट रोकिन्छ। पहिले संग्रह भएको डाटा भने महिल्न्छ — त्यसका लागि माथिको लिंक प्रयोग गर्नुहोस् वा privacy@lovemcq.com मा सम्पर्क गर्नुहोस्।",
    "कोई श्रेणी बंद करने से उस संग्रह उस क्षण से रुक जाता है। पहले संग्रह किया गया डेटा नहीं मिटता — इसके लिए ऊपर दिए लिंक का उपयोग करें या privacy@lovemcq.com पर संपर्क करें।",
)

# ── privacy ──────────────────────────────────────────────────────────────────
add("privacyTitle", "Your data", "तपाईंको डाटा", "आपका डेटा")
add("privacyAnonymousProfile", "Anonymous profile", "अनाम प्रोफाइल", "अनाम प्रोफ़ाइल")
add("privacyReference", "Reference {reference}", "सन्दर्भ {reference}", "संदर्भ {reference}", ["reference"])
add("privacyEraseData", "Erase stored data", "सुरक्षित डाटा मेटाउनुहोस्", "सहेजा डेटा मिटाएं")
add("privacyLocalChoices", "Local choices", "यस यन्त्रका विकल्प", "इस डिवाइस के विकल्प")
add("privacyEraseTitle", "Erase stored data?", "सुरक्षित डाटा मेटाउने?", "सहेजा डेटा मिटाएं?")
add(
    "privacyEraseBody",
    "This deletes the anonymous profile and every intent event stored for this device. It cannot be undone.",
    "यसले अनाम प्रोफाइल र यस यन्त्रका लागि सुरक्षित भएका सबै इन्टेन्ट घटना मेटाउँछ। यो पूर्ववत् हुँदैन।",
    "यह अनाम प्रोफ़ाइल और इस डिवाइस के लिए सहेजे गए सभी इंटेंट घटनाएं मिटा देता है। इसे पूर्ववत नहीं किया जा सकता।",
)
add("privacyErased", "Stored data erased", "सुरक्षित डाटा मेटाइयो", "सहेजा डेटा मिटा दिया गया")
add("privacyEraseFailed", "Could not erase your data. Try again.", "डाटा मेटाउन सकिएन। फेरि प्रयास गर्नुहोस्।", "डेटा मिटा नहीं सका। फिर से कोशिश करें।")
add("privacyEraseConfirm", "Erase", "मेटाउनुहोस्", "मिटाएं")
add("privacyMenu", "Privacy", "गोपनीयता", "गोपनीयता")

# ── notifications ────────────────────────────────────────────────────────────
add("notificationDailyTitle", "Daily Sprint ready ⚡", "दैनिक स्प्रिन्ट तयार छ ⚡", "दैनिक स्प्रिंट तैयार है ⚡")
add(
    "notificationDailyBody",
    "Your daily MCQs are waiting — keep the streak alive!",
    "तपाईंका दैनिक बहुविकल्पीय प्रश्न तयार छन् — स्ट्रिक जोगाउनुहोस्!",
    "आपके दैनिक बहुविकल्पीय प्रश्न तैयार हैं — स्ट्रीक जारी रखें!",
)
add("notificationsFallbackTitle", "Notification", "सूचना", "सूचना")

# ── app-level ────────────────────────────────────────────────────────────────
add("forceUpdateTitle", "Update required", "अद्यावधिक आवश्यक", "अपडेट आवश्यक")
add("forceUpdateYourVersion", "Your version: {version}", "तपाईंको संस्करण: {version}", "आपका संस्करण: {version}", ["version"])
add("forceUpdateNow", "Update now", "अहिले अद्यावधिक गर्नुहोस्", "अभी अपडेट करें")
add(
    "forceUpdateReassurance",
    "Your account and progress are safe — nothing is lost by updating.",
    "तपाईंको खाता र प्रगति सुरक्षित छ — अद्यावधिकले केही गुमाउँदैन।",
    "आपका खाता और प्रगति सुरक्षित है — अपडेट करने से कुछ नहीं खोता।",
)
add("forceUpdateStoreFailed", "Could not open the store. Visit {url}", "स्टोर खोल्न सकिएन। {url} मा जानुहोस्", "स्टोर नहीं खुल सका। {url} पर जाएं", ["url"])
add("maintenanceTitle", "We'll be right back", "हामी छिट्टै फर्कन्छौं", "हम जल्द ही वापस आ रहे हैं")
add(
    "maintenanceBody",
    "LoveMCQ is down for a short maintenance. Your account, coins and progress are safe — nothing has been lost.",
    "LoveMCQ सँक्षिप्त मर्मतका लागि बन्द छ। तपाईंको खाता, क्विन र प्रगति सुरक्षित छ — केही गुमेको छैन।",
    "LoveMCQ संक्षिप्त रखरखाव के लिए बंद है। आपका खाता, कॉइन और प्रगति सुरक्षित है — कुछ नहीं खोया गया है।",
)
add("versionUnsupported", "This app version is no longer supported.", "यो एप संस्करण अब समर्थित छैन।", "यह ऐप संस्करण अब समर्थित नहीं है।")

# ── second pass: the strings the conditional-branch scan surfaced ───────────
add("authUpdating", "Updating…", "अद्यावधिक हुँदैछ…", "अपडेट हो रहा है…")
add("authUpdatePassword", "Update password", "पासवर्ड अद्यावधिक गर्नुहोस्", "पासवर्ड अपडेट करें")
add(
    "authVerificationResentBody",
    "If that address still needs verifying, a new link is on its way. Check your inbox and spam folder.",
    "यो ठेगाना अझै प्रमाणित हुनुपर्ने छ भने नयाँ लिंक पठाइदैछौं। आफ्नो इनबक्स र स्प्याम फोल्डर हेर्नुहोस्।",
    "यदि वह पता अभी सत्यापित करना है, तो नया लिंक भेजा जा रहा है। अपना इनबॉक्स और स्पैम फ़ोल्डर देखें।",
)
add(
    "authVerificationResentHint",
    "We send a one-tap verification link to the address on your account.",
    "हामी तपाईंको खाताको ठेगानामा एक ट्यापको प्रमाणीकरण लिंक पठाउँछौं।",
    "हम आपके खाते के पते पर एक टैप का सत्यापन लिंक भेजते हैं।",
)
add("authVerificationSent", "Verification sent", "प्रमाणीकरण पठाइयो", "सत्यापन भेजा गया")
add("authResendVerification", "Resend verification email", "प्रमाणीकरण इमेल पुनः पठाउनुहोस्", "सत्यापन ईमेल फिर से भेजें")
add("calcSearchInDomain", "Search {scope} calculators…", "{scope} क्यालकुलेटर खोज्नुहोस्…", "{scope} कैलकुलेटर खोजें…", ["scope"])
add("calcSearchPlaceholder", "Search calculators…", "क्यालकुलेटर खोज्नुहोस्…", "कैलकुलेटर खोजें…")
add("calcCalculating", "Calculating…", "गणना हुँदैछ…", "गणना हो रही है…")
add("calcCalculateServer", "Calculate (server)", "गणना गर्नुहोस् (सर्भर)", "गणना करें (सर्वर)")
add("calcVia", "via {source}", "{source} मार्फत", "{source} के ज़रिए", ["source"])
add("homeMissionsReady", "{count} missions ready to claim", "{count} मिसन दावी गर्न तयार", "{count} मिशन दावा करने के लिए तैयार", ["count"])
add("homeMissionsActive", "Missions — {count} active", "मिसन — {count} सक्रिय", "मिशन — {count} सक्रिय", ["count"])
add("onboardingStartLearning", "Start Learning", "सिकाइ सुरु गर्नुहोस्", "सीखना शुरू करें")
add("onboardingContinue", "Continue", "जारी राख्नुहोस्", "जारी रखें")
add("quizSeeResults", "See Results", "नतिजा हेर्नुहोस्", "परिणाम देखें")
add("quizNextQuestion", "Next Question", "अर्को प्रश्न", "अगला प्रश्न")
add("quizAnswerSubmitted", "Answer submitted", "उत्तर पठाइयो", "उत्तर जमा हुआ")
add("quizBrowseQuizzes", "Browse Quizzes", "क्विज़हरू हेर्नुहोस्", "क्विज़ ब्राउज़ करें")
add("quizPickTopic", "Pick a Topic", "विषय छान्नुहोस्", "विषय चुनें")
add("quizSearchCourses", "Search courses…", "कोर्स खोज्नुहोस्…", "कोर्स खोजें…")
add("quizSearchTopics", "Search topics…", "विषय खोज्नुहोस्…", "विषय खोजें…")
add("quizNoCoursesYet", "No courses yet", "अहिलेसम्म कुनै कोर्स छैन", "अभी तक कोई कोर्स नहीं")
add("quizNoMatches", "No matches", "कुनै मिलान छैन", "कोई मिलान नहीं")
add(
    "quizSetsBeingPrepared",
    "Question sets for your exam are being prepared.",
    "तपाईंको परीक्षाका प्रश्न संग्रह तयार हुँदैछ।",
    "आपकी परीक्षा के प्रश्न तैयार किए जा रहे हैं।",
)
add("quizTryDifferentSearch", "Try a different search", "अर्को खोजी प्रयास गर्नुहोस्", "कोई दूसरी खोज आज़माएं")
add("quizNoTopicsYet", "No topics yet", "अहिलेसम्म कुनै विषय छैन", "अभी तक कोई विषय नहीं")
add("quizCourseNoActiveTopics", "This course has no active topics yet.", "यो कोर्समा अहिलेसम्म कुनै सक्रिय विषय छैन।", "इस कोर्स में अभी तक कोई सक्रिय विषय नहीं है।")
add("quizCourse", "Course", "कोर्स", "कोर्स")
add(
    "quizFunnelSampleBody",
    "Sample questions from our catalogue. Open the Quiz tab to play a full graded session.",
    "हाम्रो सङ्ग्रहबाट नमुना प्रश्नहरू। पूर्ण अंकयुक्त सत्र खेल्न क्विज़ ट्याब खोल्नुहोस्।",
    "हमारे कैटलॉग से नमूना प्रश्न। पूर्ण अंक वाला सत्र खेलने के लिए क्विज़ टैब खोलें।",
)
add(
    "quizFunnelPublicBody",
    "Public questions from our catalogue. Answers unlock when you create a free account.",
    "हाम्रो सङ्ग्रहबाट सार्वजनिक प्रश्नहरू। निःशुल्क खाता बनाएपछि उत्तरहरू खुल्छन्।",
    "हमारे कैटलॉग से सार्वजनिक प्रश्न। मुफ़्त खाता बनाने पर उत्तर खुलते हैं।",
)
add("quizFreshQuestions", "Fresh questions were added recently.", "हालै नयाँ प्रश्नहरू थपिएका छन्।", "हाल ही में नए प्रश्न जोड़े गए हैं।")
add("quizNewIn", "New in {scope}", "{scope} मा नयाँ", "{scope} में नया", ["scope"])
add("quizNoQuestionText", "This question has no text on the server.", "यो प्रश्नको सर्भरमा कुनै पाठ छैन।", "इस प्रश्न का सर्वर पर कोई टेक्स्ट नहीं है।")
add("quizGraded", "Graded", "अंकयुक्त", "अंक वाला")
add("quizXp", "XP", "XP", "XP")
add("quizByServer", "by server", "सर्भरद्वारा", "सर्वर द्वारा")

# ── profile ──────────────────────────────────────────────────────────────────
add("profileAvatarUploaded", "Avatar uploaded", "अवतार अपलोड भयो", "अवतार अपलोड हो गया")
add("profileAvatarUpdated", "Avatar updated", "अवतार अद्यावधिक भयो", "अवतार अपडेट हो गया")
add("profileUploadFailed", "Upload failed: {reason}", "अपलोड असफल: {reason}", "अपलोड विफल: {reason}", ["reason"])
add("profileEditName", "Edit name", "नाम सम्पादन गर्नुहोस्", "नाम संपादित करें")
add("profileDisplayName", "Display name", "प्रदर्शित नाम", "प्रदर्शित नाम")
add("profileUpdated", "Profile updated", "प्रोफाइल अद्यावधिक भयो", "प्रोफ़ाइल अपडेट हो गया")
add("profileUpdateFailed", "Update failed: {reason}", "अद्यावधिक असफल: {reason}", "अपडेट विफल: {reason}", ["reason"])
add(
    "profileShareCardText",
    "My LoveMCQ profile — Level {level} Engineer. https://lovemcq.com",
    "मेरो LoveMCQ प्रोफाइल — तह {level} इन्जिनियर। https://lovemcq.com",
    "मेरा LoveMCQ प्रोफ़ाइल — स्तर {level} इंजीनियर। https://lovemcq.com",
    ["level"],
)
add("profileShareFailed", "Share failed: {reason}", "साझेदारी असफल: {reason}", "साझा करना विफल: {reason}", ["reason"])
add("profileShareCard", "Share card", "कार्ड साझेदार गर्नुहोस्", "कार्ड साझा करें")
add("profileLevel", "Lv {level}", "तह {level}", "स्तर {level}", ["level"])
add("profileChangeAvatar", "Change avatar", "अवतार परिवर्तन गर्नुहोस्", "अवतार बदलें")
add("profileEditAvatar", "Edit avatar", "अवतार सम्पादन गर्नुहोस्", "अवतार संपादित करें")
add("profileStreak", "Streak", "स्ट्रिक", "स्ट्रीक")
add("profileStreakDays", "{days}d", "{days} दिन", "{days} दिन", ["days"])
add("profileSkillRadar", "Skill Radar", "सीप रेडार", "स्किल रडार")
add("profileSkillsFailed", "Skills failed: {reason}", "सीप लोड असफल: {reason}", "स्किल लोड विफल: {reason}", ["reason"])
add("profileAchievements", "Achievements", "उपलब्धि", "उपलब्धियां")
add("profileAchievementsLoadFailed", "Could not load achievements", "उपलब्धि लोड गर्न सकिएन", "उपलब्धियां लोड नहीं हो सकीं")
add(
    "profileNoBadges",
    "No badges yet — complete quizzes to earn them!",
    "अहिलेसम्म कुनै ब्याज छैन — क्विज़ पूरा गरेर कमाउनुहोस्!",
    "अभी तक कोई बैज नहीं — क्विज़ पूरे करके कमाएं!",
)
add("profileUnlocked", "Unlocked", "खुला", "अनलॉक")
add(
    "profileSkillRadarEmpty",
    "Take quizzes to reveal your skill radar.",
    "आफ्नो सीप रेडार देख्न क्विज़ खेल्नुहोस्।",
    "अपना स्किल रडार देखने के लिए क्विज़ खेलें।",
)
add(
    "profileSkillRadarEmptyHint",
    "Answer more categories to reveal your skill radar.",
    "आफ्नो सीप रेडार देख्न थप श्रेणीहरूमा उत्तर दिनुहोस्।",
    "अपना स्किल रडार देखने के लिए अधिक श्रेणियों के प्रश्नों के उत्तर दें।",
)
add("profileLearning", "Learning — tracks & AI tutor", "सिकाइ — ट्र्याक र AI ट्युटर", "सीखना — ट्रैक और AI ट्यूटर")
add("profileLearningSub", "study plans • revisions • tutor", "अध्ययन योजना • दोहोराइ • ट्युटर", "अध्ययन योजना • दोहराव • ट्यूटर")
add("profileEice", "Exam Intelligence (EICE)", "परीक्षा बुद्धि (EICE)", "परीक्षा बुद्धि (EICE)")
add("profileEiceSub", "coach • triage • sprint", "कोच • त्रायज • स्प्रिन्ट", "कोच • ट्रायेज • स्प्रिंट")
add("profilePscSub", "exam blueprints & syllabus", "परीक्षा ढाँचा र पाठ्यक्रम", "परीक्षा ढांचा और पाठ्यक्रम")
add("profilePracticeSub", "drill bookmarks • weak topics", "बुकमार्क ड्रिल • कमजोर विषय", "बुकमार्क ड्रिल • कमजोर विषय")
add("profileLeaderboardSub", "global • friends • league", "विश्व • साथी • लिग", "विश्व • दोस्त • लीग")
add("profileContests", "Contests", "प्रतियोगिता", "प्रतियोगिताएं")
add("profileContestsSub", "live quizzes & leaderboards", "प्रत्यक्ष क्विज़ र लिडरबोर्ड", "लाइव क्विज़ और लीडरबोर्ड")
add("profileLiveEvents", "Live events", "प्रत्यक्ष कार्यक्रम", "लाइव कार्यक्रम")
add("profileLiveEventsSub", "scheduled sessions & check-in", "तोकिएका सत्र र चेक-इन", "निर्धारित सत्र और चेक-इन")
add("profileCoaching", "Coaching", "कोचिङ", "कोचिंग")
add("profileCoachingSub", "weak areas • readiness • sprint", "कमजोर क्षेत्र • तयारी • स्प्रिन्ट", "कमजोर क्षेत्र • तैयारी • स्प्रिंट")
add("profileSearchSub", "find any question", "कुनै पनि प्रश्न खोज्नुहोस्", "कोई भी प्रश्न खोजें")
add("profileNotificationsSub", "activity & reminders", "गतिविधि र सम्झना", "गतिविधि और याद दिलाना")
add("profileSocial", "Social & Referral", "सामाजिक र रेफरल", "सोशल और रेफरल")
add("profileSocialSub", "share • streak • leaderboard", "साझेदारी • स्ट्रिक • लिडरबोर्ड", "साझा • स्ट्रीक • लीडरबोर्ड")
add("profileWalletSub", "coins & ledger", "क्विन र खाता", "कॉइन और बही")
add("profileAchievementsSub", "streak + badges", "स्ट्रिक + ब्याज", "स्ट्रीक + बैज")
add("profileOffline", "Offline content", "अफलाइन सामग्री", "ऑफ़लाइन सामग्री")
add("profileOfflineSub", "cached packs + prefetch", "क्यास गरिएका प्याक + प्रीफेच", "कैश किए गए पैक + प्रीफ़ेच")
add("profileCalculatorsSub", "Civil formula engines", "सिभिल सूत्र इन्जिन", "सिविल फ़ॉर्मूला इंजन")
add("profileSettingsSub", "language • biometrics • logout", "भाषा • बायोमेट्रिक • लगआउट", "भाषा • बायोमेट्रिक • लॉगआउट")

# ── settings ────────────────────────────────────────────────────────────────
add(
    "settingsSubscriptionActive",
    "Subscription must be cancelled before deletion",
    "खाता मेटाउनुअघि सदस्यता रद्द गर्नुपर्छ",
    "खाता मिटाने से पहले सदस्यता रद्द करनी होगी",
)
add(
    "settingsDeleteFailed",
    "Could not delete account — please try again",
    "खाता मेटाउन सकिएन — कृपया फेरि प्रयास गर्नुहोस्",
    "खाता मिटा नहीं सका — कृपया फिर से कोशिश करें",
)
add("settingsAccountDeleted", "Your account has been deleted", "तपाईंको खाता मेटाइएको छ", "आपका खाता मिटा दिया गया है")
add(
    "settingsNoBiometrics",
    "No biometrics enrolled on this device",
    "यस यन्त्रमा कुनै बायोमेट्रिक दर्ता छैन",
    "इस डिवाइस पर कोई बायोमेट्रिक दर्ज नहीं है",
)
add(
    "settingsLanguageLocalOnly",
    "Language saved on this device only — could not reach the server.",
    "भाषा यस यन्त्रमा मात्र सुरक्षित भयो — सर्भरसम्म पुग्न सकिएन।",
    "भाषा केवल इस डिवाइस पर सहेजी गई — सर्वर तक नहीं पहुँच सके।",
)
add(
    "settingsAppearanceLocalOnly",
    "Appearance saved on this device only — could not reach the server.",
    "रूप यस यन्त्रमा मात्र सुरक्षित भयो — सर्भरसम्म पुग्न सकिएन।",
    "रूप केवल इस डिवाइस पर सहेजा गया — सर्वर तक नहीं पहुँच सके।",
)
add("settingsAppearanceSection", "Appearance", "रूप", "रूप")
add("settingsAppearance", "Appearance", "रूप", "रूप")
add("settingsLight", "Light", "हल्का", "हल्का")
add("settingsDark", "Dark", "गाढा", "अंधेरा")
add("settingsSystemDefault", "System default", "प्रणालीको सान्दर्भ", "सिस्टम डिफ़ॉल्ट")
add("settingsAppLanguage", "App language", "एपको भाषा", "ऐप की भाषा")
add("settingsBiometricLock", "Biometric app lock", "बायोमेट्रिक एप लक", "बायोमेट्रिक ऐप लॉक")
add(
    "settingsBiometricLockSub",
    "Require biometrics after 30s in background",
    "पृष्ठभूमिमा ३० सेकेन्डपछि बायोमेट्रिक माग्नुहोस्",
    "बैकग्राउंड में 30 सेकंड बाद बायोमेट्रिक माँगें",
)
add(
    "settingsPrivacySub",
    "Analytics, functional and marketing consent",
    "विश्लेषण, कार्यक्षम र प्रचारको सहमति",
    "विश्लेषण, कार्यक्षम और प्रचार की सहमति",
)
add(
    "settingsAiUsageSub",
    "What AI used on your behalf, by feature",
    "तपाईंको तर्फमा AI ले के प्रयोग गर्यो, सुविधाअनुसार",
    "आपकी ओर से AI ने क्या इस्तेमाल किया, सुविधा के अनुसार",
)
add(
    "settingsAiKeysSub",
    "Run AI features on your own provider quota",
    "AI सुविधाहरू आफ्नै प्रोभाइडरको कोटामा चलाउनुहोस्",
    "AI सुविधाएं अपने प्रोवाइडर के कोटे पर चलाएं",
)
add("settingsLogOut", "Log out", "लगआउट", "लॉग आउट")
add("settingsDeleteAccount", "Delete account", "खाता मेटाउनुहोस्", "खाता मिटाएं")
add(
    "settingsDeleteAccountSub",
    "Permanently erase your account, attempts and purchases",
    "तपाईंको खाता, प्रयास र खरोद स्थायी रूपमा मेटाउनुहोस्",
    "आपका खाता, प्रयास और खरीद स्थायी रूप से मिटाएं",
)
add("settingsDeleteAccountTitle", "Delete account?", "खाता मेटाउने?", "खाता मिटाएं?")
add(
    "settingsDeleteAccountBody",
    "This permanently deletes your account, quiz history, coins and purchases. This cannot be undone.",
    "यसले तपाईंको खाता, क्विज़ इतिहास, क्विन र खरोद स्थायी रूपमा मेटाउँछ। यो पूर्ववत् हुँदैन।",
    "यह आपका खाता, क्विज़ इतिहास, कॉइन और खरीद स्थायी रूप से मिटा देता है। इसे पूर्ववत नहीं किया जा सकता।",
)
add(
    "settingsTypeDeleteToConfirm",
    "Type 'DELETE' to confirm",
    "पुष्टि गर्न 'DELETE' लेख्नुहोस्",
    "पुष्टि करने के लिए 'DELETE' लिखें",
)
add("settingsDeleteConfirm", "Delete", "मेटाउनुहोस्", "मिटाएं")

# ── streak ──────────────────────────────────────────────────────────────────
add("streakRefresh", "Refresh", "ताजा गर्नुहोस्", "रिफ्रेश करें")
add("streakNoneTitle", "No streak yet", "अहिलेसम्म कुनै स्ट्रिक छैन", "अभी तक कोई स्ट्रीक नहीं")
add(
    "streakNoneBody",
    "Complete a quiz to start your fire streak.",
    "आफ्नो स्ट्रिक सुरु गर्न एउटा क्विज़ पूरा गर्नुहोस्।",
    "अपनी स्ट्रीक शुरू करने के लिए एक क्विज़ पूरा करें।",
)
add("streakCalendar", "Calendar", "पात्रो", "कैलेंडर")
add(
    "streakOnFire",
    "You are on fire today — keep it up!",
    "आज तपाईंको स्ट्रिक उत्कर्ष छ — यसै गरिरहनुहोस्!",
    "आज आपकी स्ट्रीक जोश में है — ऐसे ही बनाए रखें!",
)
add("streakProtect", "Protect your streak", "आफ्नो स्ट्रिक जोगाउनुहोस्", "अपनी स्ट्रीक बचाएं")
add("streakFrozen", "Streak frozen for 30 days!", "स्ट्रिक ३० दिनका लागि फ्रिज गरियो!", "स्ट्रीक 30 दिन के लिए फ्रीज़ हो गई!")
add("streakCurrent", "Current streak", "हालको स्ट्रिक", "वर्तमान स्ट्रीक")
add("streakDaysUnit", "days", "दिन", "दिन")
add("streakBest", "Best: {count} days", "उत्कृष्ट: {count} दिन", "सर्वश्रेष्ठ: {count} दिन", ["count"])
add("streakMultiplier", "multiplier", "गुणक", "गुणक")
add(
    "streakMaxMultiplier",
    "Max multiplier reached — legendary!",
    "अधिकतम गुणक प्राप्त — किंवदन्ती!",
    "अधिकतम गुणक प्राप्त — किंवदंती!",
)
add(
    "streakDaysToNextTier",
    "{current} / {total} days to next tier",
    "अर्को तहसम्म {current} / {total} दिन",
    "अगले स्तर तक {current} / {total} दिन",
    ["current", "total"],
)
add(
    "streakTiers",
    "1–6d → 1.0× • 7–29d → 1.5× • 30–99d → 2.0× • 100+d → 3.0×",
    "१–६ दिन → १.०× • ७–२९ दिन → १.५× • ३०–९९ दिन → २.०× • १००+ दिन → ३.०×",
    "1–6 दिन → 1.0× • 7–29 दिन → 1.5× • 30–99 दिन → 2.0× • 100+ दिन → 3.0×",
)
add("streakFreezeSection", "Streak freeze", "स्ट्रिक फ्रिज", "स्ट्रीक फ्रीज़")
add("streakFreezeLeft", "{count} left", "{count} बाँकी", "{count} बचे", ["count"])
add("streakFrozenUntil", "Frozen until {date}", "{date} सम्म फ्रिज", "{date} तक फ्रीज़", ["date"])
add(
    "streakFreezeHint",
    "Spend 50 coins to freeze streak for 30 days when you cannot play. Donor badge required.",
    "खेल्न नसक्दा ३० दिनका लागि स्ट्रिक फ्रिज गर्न ५० क्विन खर्च्नुहोस्। दानकार ब्याज आवश्यक।",
    "खेल न पाएँदा 30 दिनका लिए स्ट्रीक फ्रीज़ गर्न 50 कॉइन खर्च्नुहोस्। दानकर्ता बैज आवश्यक।",
)
add("streakExtendFreeze", "Extend freeze", "फ्रिज थप्नुहोस्", "फ्रीज़ बढाउनुहोस्")
add(
    "streakFreezeAction",
    "Freeze streak (50 coins)",
    "स्ट्रिक फ्रिज गर्नुहोस् (५० क्विन)",
    "स्ट्रीक फ्रीज़ करें (50 कॉइन)",
)
add("streakRepairTitle", "Repair a missed day", "छुटेको दिन मर्मत गर्नुहोस्", "छूटे दिन को मरम्मत करें")
add("streakRepairAction", "Repair streak", "स्ट्रिक मर्मत गर्नुहोस्", "स्ट्रीक मरम्मत करें")
add("streakInsurance", "Streak insurance", "स्ट्रिक बीमा", "स्ट्रीक बीमा")
add("streakInsuranceChecking", "Checking insurance…", "बीमा जाँच्दै…", "बीमा जांच रहे हैं…")
add("streakBuy", "Buy", "किन्नुहोस्", "खरीदें")
add("streakUseNow", "Use now", "अहिले प्रयोग गर्नुहोस्", "अभी उपयोग करें")
add("streakWager", "Streak wager", "स्ट्रिक वागर", "स्ट्रीक वेजर")
add(
    "streakWagerDescription",
    "Stake coins on hitting a target streak. Meet it and you win the pot back with interest — miss and the coins are gone.",
    "लक्ष्य स्ट्रिक पुग्न क्विन लगाउनुहोस्। पुगेमा ब्याजसहित पुरोट फर्कन्छ, नपुगे क्विन गुम्छ।",
    "लक्ष्य स्ट्रीक तक पहुँचने के लिए कॉइन लगाएं। पहुँच गए तो ब्याज सहित पूरी जैसी वापस, नहीं पहुँचे तो कॉइन चले जाएंगे।",
)
add(
    "streakWagerDay",
    "Day {current} of {total} — keep playing to win {reward} coins.",
    "{total} मध्येको {current} दिन — {reward} क्विन जित्न खेलिरहनुहोस्।",
    "{total} में से {current} दिन — {reward} कॉइन जीतने के लिए खेलते रहें।",
    ["current", "total", "reward"],
)
add("streakWagerStart", "Start a wager", "वागर सुरु गर्नुहोस्", "वेजर शुरू करें")
add("streakWagerInProgress", "Wager in progress", "वागर चलिरहेको छ", "वेजर चल रहा है")
add("streakWagerStartTitle", "Start a streak wager", "स्ट्रिक वागर सुरु गर्नुहोस्", "स्ट्रीक वेजर शुरू करें")
add(
    "streakWagerStartBody",
    "Hit the target streak to win double. Miss it and the stake is gone.",
    "दुब्बे जित्न लक्ष्य स्ट्रिक पुग्नुहोस्। नपुगे लगाइएको क्विन गुम्छ।",
    "दुगना जीतने के लिए लक्ष्य स्ट्रीक तक पहुँचें। नहीं पहुँचे तो लगाई गई रकम चली जाएगी।",
)
add("streakWagerStake", "Stake (coins)", "लगाउने क्विन", "लगाने वाले कॉइन")
add("streakWagerDays", "Days to sustain", "कायम राख्ने दिन", "बनाए रखने वाले दिन")
add("streakXpMultiplier", "×{value} XP", "×{value} XP", "×{value} XP", ["value"])
add("streakWagerProgress", "{percent}% complete", "{percent}% पूरा", "{percent}% पूरा", ["percent"])
add("streakFreezeDuration", "30 days", "३० दिन", "30 दिन")
add("streakWagerDaysCount", "{count} days", "{count} दिन", "{count} दिन", ["count"])
add(
    "streakWagerSummary",
    "Wager {coins} coins for {days} days",
    "{days} दिनका लागि {coins} क्विनको वागर",
    "{days} दिन के लिए {coins} कॉइन का वेजर",
    ["coins", "days"],
)

# ── tutor ───────────────────────────────────────────────────────────────────
add("tutorStudyPlan", "Study Plan", "अध्ययन योजना", "अध्ययन योजना")
add("tutorPlanDay", "Day {day}", "दिन {day}", "दिन {day}", ["day"])
add("tutorTrendStable", "stable", "स्थिर", "स्थिर")
add("tutorRevision", "Revision", "दोहोराइ", "दोहराव")
add("tutorChat", "Chat", "कुराकानी", "चैट")
add("tutorPlanTab", "Plan", "योजना", "योजना")
add("tutorInsights", "Insights", "विश्लेषण", "विश्लेषण")
add("tutorRevisions", "Revisions", "दोहोराइ", "दोहराव")
add("tutorWeekly", "Weekly", "साप्ताहिक", "साप्ताहिक")
add("tutorNoTasksToday", "No tasks today — check back tomorrow", "आज कुनै काम छैन — भोलि हेर्नुहोस्", "आज कोई काम नहीं — कल देखें")
add("tutorDone", "Done", "पूरा", "पूर्ण")
add("tutorTasksDone", "{done}/{total} tasks", "{done}/{total} काम", "{done}/{total} काम", ["done", "total"])
add("tutorDayCompleted", "Day completed — plan updated.", "दिन पूरा भयो — योजना अद्यावधिक भयो।", "दिन पूरा हुआ — योजना अपडेट हुई।")
add("tutorMarkDayComplete", "Mark day complete", "दिन पूरा भएको जनाउनुहोस्", "दिन पूरा चिह्नित करें")
add("tutorYourPlan", "Your plan — {title}", "तपाईंको योजना — {title}", "आपकी योजना — {title}", ["title"])
add("tutorPlanDays", "{days} days • current {current}", "{days} दिन • हालको {current}", "{days} दिन • वर्तमान {current}", ["days", "current"])
add(
    "tutorPlanNoDays",
    "Plan has no days yet — onboarding will generate it.",
    "योजनामा अहिलेसम्म दिन छैनन् — सुरुवातीले यो बनाउनेछ।",
    "योजना में अभी तक दिन नहीं हैं — ऑनबोर्डिंग इसे बनाएगी।",
)
add("tutorMoreDays", "+ {count} more days", "+ {count} थप दिन", "+ {count} और दिन", ["count"])
add("tutorAdjustPlan", "Adjust plan", "योजना मिलाउनुहोस्", "योजना बदलें")
add("tutorNoPlanYet", "No plan yet", "अहिलेसम्म कुनै योजना छैन", "अभी तक कोई योजना नहीं")
add(
    "tutorOnboardingRequired",
    "Complete tutor onboarding to generate your personalized study plan.",
    "तपाईंको व्यक्तिगत अध्ययन योजना बनाउन ट्युटर सुरुवाती पूरा गर्नुहोस्।",
    "आपकी व्यक्तिगत अध्ययन योजना बनाने के लिए ट्यूटर ऑनबोर्डिंग पूरा करें।",
)
add(
    "tutorStartOnboarding",
    "Start onboarding",
    "सुरुवाती सुरु गर्नुहोस्",
    "ऑनबोर्डिंग शुरू करें",
)
add(
    "tutorAdjustExample",
    "e.g., \"I can do 3h/day\" or \"Focus more on soil mechanics\"",
    "जस्तै, \"म दिनमा ३ घण्टा गर्न सक्छु\" वा \"माटोको यान्त्रिकीमा बढी ध्यान दिन्छु\"",
    "जैसे, \"मैं रोज़ 3 घंटे कर सकता हूं\" या \"मिट्टी की यांत्रिकी पर अधिक ध्यान दें\"",
)
add("tutorAdjustPrompt", "How should we adjust?", "कसरी मिलाउने?", "कैसे बदलें?")
add("tutorAdjustRequested", "Plan adjustment requested.", "योजना मिलाउने अनुरोध भयो।", "योजना बदलने का अनुरोध भेजा गया।")
add("tutorSubmit", "Submit", "पेश गर्नुहोस्", "जमा करें")
add("tutorProjectedScore", "Projected score", "अनुमानित अंक", "अनुमानित अंक")
add("tutorConfidence", "Confidence {confidence}% • {trend}", "विश्वास {confidence}% • {trend}", "विश्वास {confidence}% • {trend}", ["confidence", "trend"])
add("tutorWeakAreas", "Weak areas", "कमजोर क्षेत्र", "कमजोर क्षेत्र")
add(
    "tutorNoWeakAreas",
    "No weak areas — great work! Keep practicing to stay sharp.",
    "कुनै कमजोर क्षेत्र छैन — उत्कृष्ट काम! तल्कुल तयार रहनुहोस्।",
    "कोई कमजोर क्षेत्र नहीं — बहुत बढ़िया! तेज़ रहने के लिए अभ्यास जारी रखें।",
)
add("tutorAccuracy", "Accuracy {accuracy}% • {attempts} attempts", "शुद्धता {accuracy}% • {attempts} प्रयास", "शुद्धता {accuracy}% • {attempts} प्रयास", ["accuracy", "attempts"])
add("tutorNoRevisionsDue", "No revisions due — you are on track.", "कुनै दोहोराइ बाँकी छैन — तपाईं कुशलमा हुनुहुन्छ।", "कोई दोहराव बाकी नहीं — आप सही रास्ते पर हैं।")
add("tutorDueLabel", "due {date}", "{date} सम्म", "{date} तक", ["date"])
add(
    "tutorTopicDue",
    "{topic} • due {date}",
    "{topic} • {date} सम्म",
    "{topic} • {date} तक",
    ["topic", "date"],
)
add("tutorCompleted", "Completed", "पूरा भयो", "पूरा हुआ")
add("tutorOverdue", "Overdue", "समय बित्यो", "समय बीत चुका")
add("tutorDue", "Due", "बाकी", "बाकी")
add("tutorWeekRange", "Week {start} → {end}", "हप्ता {start} → {end}", "सप्ताह {start} → {end}", ["start", "end"])
add("tutorAvgScore", "Avg score", "औसत अंक", "औसत अंक")
add("tutorHours", "Hours", "घण्टा", "घंटे")
add("tutorCompletion", "{percent}% completion", "{percent}% पूरा", "{percent}% पूरा", ["percent"])
add("tutorHighlights", "Highlights", "मुख्य कुराहरू", "मुख्य बातें")
add("tutorWeeklyReportPending", "Weekly report appears after a week of activity.", "हप्ताको गतिविधि पछि साप्ताहिक प्रतिवेदन देखिन्छ।", "एक सप्ताह की गतिविधि के बाद साप्ताहिक रिपोर्ट दिखेगी।")
add(
    "tutorOnboardingSaved",
    "Onboarding saved — plan will generate shortly.",
    "सुरुवाती सुरक्षित भयो — योजना छिट्टै बनाइनेछ।",
    "ऑनबोर्डिंग सहेज ली गई — योजना जल्द बनेगी।",
)
add(
    "tutorOnboardingTitle",
    "Tutor Onboarding",
    "ट्युटर सुरुवाती",
    "ट्यूटर ऑनबोर्डिंग",
)
add("tutorPersonalised", "Personalized tutor", "व्यक्तिगत ट्युटर", "व्यक्तिगत ट्यूटर")
add(
    "tutorOnboardingExplain",
    "Tell us your goal — the server builds your plan. No user_id required (token-bound).",
    "आफ्नो लक्ष्य बताउनुहोस् — सर्भरले तपाईंको योजना बनाउँछ। user_id चाहिन्छैन (टोकनबाट)।",
    "अपना लक्ष्य बताएं — सर्वर आपकी योजना बनाएगा। user_id की ज़रूरत नहीं (टोकन से)।",
)
add("tutorSessionLabel", "Session: {session}", "सत्र: {session}", "सत्र: {session}", ["session"])
add("tutorYourGoal", "Your goal", "तपाईंको लक्ष्य", "आपका लक्ष्य")
add("tutorGoalExample", "e.g., Crack PSC Civil in 6 months", "जस्तै, ६ महिनामा PSC सिभिल क्र्याक गर्ने", "जैसे, 6 महीने में PSC सिविल क्रैक करना")
add("tutorCurrentLevel", "Current level", "हालको तह", "वर्तमान स्तर")
add("tutorLevelExample", "e.g., Final year B.E. Civil", "जस्तै: B.E. सिभिल अन्तिम वर्ष", "जैसे: B.E. सिविल अंतिम वर्ष")
add("tutorHoursPerDay", "Hours per day", "दिनमा घण्टा", "प्रतिदिन घंटे")
add("tutorHoursExample", "e.g., 2", "जस्तै: २", "जैसे: 2")
add(
    "tutorOnboardingComplete",
    "Onboarding complete — your plan is ready.",
    "सुरुवाती पूरा भयो — तपाईंको योजना तयार छ।",
    "ऑनबोर्डिंग पूरा हुई — आपकी योजना तैयार है।",
)
add("tutorViewPlan", "View Plan", "योजना हेर्नुहोस्", "योजना देखें")
add(
    "tutorCompleteOnboarding",
    "Complete onboarding",
    "सुरुवाती पूरा गर्नुहोस्",
    "ऑनबोर्डिंग पूरा करें",
)
add("tutorSkipToChat", "Skip → Chat with tutor", "छोड्नुहोस् → ट्युटरसँग कुराकानी", "छोड़ें → ट्यूटर से चैट")
add(
    "tutorSavedToAccount",
    "Saved to your account. Safe to retry if the connection drops.",
    "तपाईंको खातामा सुरक्षित भयो। जडान बिच्छ भने फेरि प्रयास गर्न सकिन्छ।",
    "आपके खाते में सहेजा गया। कनेक्शन टूटे तो फिर से कोशिश करना सुरक्षित है।",
)
add("tutorTitle", "AI Tutor", "AI ट्युटर", "AI ट्यूटर")
add("tutorClearChat", "Clear chat", "कुराकानी हटाउनुहोस्", "चैट साफ़ करें")
add(
    "tutorNotEnoughHistory",
    "Not enough history yet — complete a few quizzes to personalize.",
    "अहिलेसम्म पर्याप्त इतिहास छैन — व्यक्तिगत बनाउन केही क्विज़ पूरा गर्नुहोस्।",
    "अभी पर्याप्त इतिहास नहीं — व्यक्तिगत बनाने के लिए कुछ क्विज़ पूरे करें।",
)
add("tutorDismiss", "Dismiss", "हटाउनुहोस्", "खारिज करें")
add(
    "tutorWriting",
    "The tutor is writing its reply. It can take a moment on longer questions.",
    "ट्युटरले आफ्नो जवाफ लेख्दैछ। लामो प्रश्नमा केही समय लाग्न सक्छ।",
    "ट्यूटर अपना उत्तर लिख रहा है। लंबे प्रश्न में कुछ समय लग सकता है।",
)
add("tutorAskAnything", "Ask anything", "केही पनि सोध्नुहोस्", "कुछ भी पूछें")
add(
    "tutorChatExplain",
    "Exam concepts, beam deflection, soil mechanics — AI answers via Laravel gateway (never direct provider).",
    "परीक्षाका कन्सेप्ट, बिम डिफ्लेक्सन, माटोको यान्त्रिकी — AI उत्तर Laravel गेटवेबहरूबाट दिन्छ (कहिल्यै सिधै प्रोभाइडरबाट होइन)।",
    "परीक्षा के अवधारणाएं, बीम डिफ्लेक्शन, मिट्टी की यांत्रिकी — AI उत्तर Laravel गेटवे से देता है (कभी सीधे प्रोवाइडर से नहीं)।",
)
add("tutorExample1", "Explain proctor compaction", "प्रोक्टर कम्प्याक्सन बुझाउनुहोस्", "प्रोक्टर कम्पैक्शन समझाएं")
add("tutorExample2", "Weekly plan help", "साप्ताहिक योजनामा मद्दत", "साप्ताहिक योजना में मदद")
add("tutorExample3", "Weak areas?", "कमजोर क्षेत्रहरू?", "कमजोर क्षेत्र?")
add("tutorTyping", "Tutor is typing…", "ट्युटर लेख्दैछ…", "ट्यूटर लिख रहा है…")
add("tutorInputHint", "Ask tutor…", "ट्युटरलाई सोध्नुहोस्…", "ट्यूटर से पूछें…")

# ── AI settings ─────────────────────────────────────────────────────────────
add("aiUsageTitle", "Your AI usage", "तपाईंको AI प्रयोग", "आपका AI का उपयोग")
add("aiUsageOverview", "Overview", "समग्र", "अवलोकन")
add("aiUsageRequests", "requests", "अनुरोध", "अनुरोध")
add("aiUsageTokens", "tokens", "टोकन", "टोकन")
add("aiUsageTutorChats", "tutor chats (all time)", "ट्युटर कुराकानी (सबै समय)", "ट्यूटर चैट (सभी समय)")
add("aiUsageNone", "No AI features were used in this period.", "यो अवधिमा कुनै AI सुविधा प्रयोग भएको छैन।", "इस अवधि में कोई AI सुविधा उपयोग नहीं हुई।")
add("aiUsageByFeature", "By feature", "सुविधाअनुसार", "सुविधा के अनुसार")
add("aiUsageTutorConversations", "Tutor conversations", "ट्युटर कुराकानीहरू", "ट्यूटर बातचीत")
add("aiUsageNoConversations", "No tutor conversations yet.", "अहिलेसम्म कुनै ट्युटर कुराकानी छैन।", "अभी तक कोई ट्यूटर बातचीत नहीं।")
add("aiUsageLoadMoreConversations", "Load more conversations", "थप कुराकानीहरू हेर्नुहोस्", "और बातचीत लोड करें")
add("aiUsageWeeklyReport", "Weekly report card", "साप्ताहिक प्रतिवेदन", "साप्ताहिक रिपोर्ट कार्ड")
add("aiUsageNoWeeks", "No weekly summaries stored yet.", "अहिलेसम्म कुनै साप्ताहिक सारांश सुरक्षित छैन।", "अभी तक कोई साप्ताहिक सारांश सहेजा नहीं गया।")
add("aiUsageLoadMoreWeeks", "Load more weeks", "थप हप्ता हेर्नुहोस्", "और सप्ताह लोड करें")
add("aiUsageConversationNumber", "Conversation #{number}", "कुराकानी #{number}", "बातचीत #{number}", ["number"])
add("aiUsageQuestionNumber", "Question {number}", "प्रश्न {number}", "प्रश्न {number}", ["number"])
add("aiUsageTurns", "{count} turns", "{count} पटक", "{count} बार", ["count"])
add("aiUsageWeekOf", "Week of {date}", "{date} को हप्ता", "{date} का सप्ताह", ["date"])
add(
    "aiUsageWeekSummary",
    "{accuracy}% accuracy • {xp} XP • {coins} coins • {streak} day streak",
    "{accuracy}% शुद्धता • {xp} XP • {coins} क्विन • {streak} दिन स्ट्रिक",
    "{accuracy}% शुद्धता • {xp} XP • {coins} कॉइन • {streak} दिन स्ट्रीक",
    ["accuracy", "xp", "coins", "streak"],
)
add("aiUsageHoursShort", "{hours}h", "{hours} घ", "{hours} घं", ["hours"])
add("aiKeysTitle", "Your AI keys", "तपाईंका AI कुञ्जीहरू", "आपकी AI कुंजियां")
add(
    "aiKeysExplain",
    "Your key is encrypted on our servers and never shown again. Only the last four characters are ever displayed.",
    "तपाईंको कुञ्जी हाम्रो सर्भरमा इन्क्रिप्टेड हुन्छ र पछि कहिल्यै देखाइँदैन। पछिल्लो चार अक्षर मात्र देखिन्छ।",
    "आपकी कुंजी हमारे सर्वर पर एन्क्रिप्ट होती है और कभी दोबारा नहीं दिखती। केवल अंतिम चार अक्षर दिखते हैं।",
)
add("aiKeysAddTitle", "Add a key", "कुञ्जी थप्नुहोस्", "कुंजी जोड़ें")
add("aiKeysNoneYet", "No keys yet", "अहिलेसम्म कुनै कुञ्जी छैन", "अभी तक कोई कुंजी नहीं")
add(
    "aiKeysNoneExplain",
    "Add a provider key to run AI features on your own quota instead of the shared one.",
    "साझा कोटामा होरुनेभन्दा आफ्नै कोटामा AI सुविधाहरू चलाउन प्रोभाइडर कुञ्जी थप्नुहोस्।",
    "साझा कोटे के बजाय अपने कोटे पर AI सुविधाएं चलाने के लिए प्रोवाइडर कुंजी जोड़ें।",
)
add("aiKeysStored", "Stored keys", "सुरक्षित कुञ्जीहरू", "सहेजी कुंजियां")
add("aiKeysTokensUsed", "{used} of {total} daily tokens used", "दैनिक {total} टोकनमध्ये {used} प्रयोग भयो", "{total} दैनिक टोकन में से {used} उपयोग", ["used", "total"])
add("aiKeysRevoke", "Revoke", "रद्द गर्नुहोस्", "रद्द करें")
add("aiKeysTooShort", "The key must be at least 8 characters", "कुञ्जी कम्तीमा ८ अक्षरको हुनुपर्छ", "कुंजी कम से कम 8 अक्षर की होनी चाहिए")
add("aiKeysAddProvider", "Add a provider key", "प्रोभाइडर कुञ्जी थप्नुहोस्", "प्रोवाइडर कुंजी जोड़ें")
add("aiKeysProvider", "Provider", "प्रोभाइडर", "प्रोवाइडर")
add("aiKeysApiKey", "API key", "API कुञ्जी", "API कुंजी")
add("aiKeysSentOnce", "Sent once and never shown again.", "एक पटक पठाइन्छ अनि कहिल्यै देखाइँदैन।", "एक बार भेजा जाता है और कभी दोबारा नहीं दिखता।")
add("aiKeysLabelOptional", "Label (optional)", "लेबल (वैकल्पिक)", "लेबल (वैकल्पिक)")
add("aiKeysBaseUrl", "Base URL", "आधार URL", "बेस URL")
add("aiKeysBaseUrlHint", "https://api.example.com/v1", "https://api.example.com/v1", "https://api.example.com/v1")
add("aiKeysBaseUrlRequired", "Enter the base URL for this provider", "यस प्रोभाइडरको आधार URL लेख्नुहोस्", "इस प्रोवाइडर का बेस URL दर्ज करें")
add("aiKeysBaseUrlInvalid", "Enter a valid https URL", "मान्य https URL लेख्नुहोस्", "मान्य https URL दर्ज करें")
add("aiKeysSaveKey", "Save key", "कुञ्जी सुरक्षित गर्नुहोस्", "कुंजी सहेजें")
add("aiKeysSaved", "{name} saved. It is encrypted on our servers and never shown again.", "{name} सुरक्षित भयो। यो हाम्रो सर्भरमा इन्क्रिप्टेड हुन्छ अनि कहिल्यै देखाइँदैन।", "{name} सहेजी गई। यह हमारे सर्वर पर एन्क्रिप्ट है और कभी दोबारा नहीं दिखेगी।", ["name"])
add("aiKeysRevoked", "Key revoked.", "कुञ्जी रद्द गरियो।", "कुंजी रद्द कर दी गई।")

# ── practice ────────────────────────────────────────────────────────────────
add("practiceBookmarks", "Bookmarks", "बुकमार्क", "बुकमार्क")
add("practiceWeakTopics", "Weak Topics", "कमजोर विषय", "कमजोर विषय")
add("practiceSelfChallenge", "Self Challenge", "आफैँ चुनौती", "स्वयं चुनौती")
add("practiceHistory", "History", "इतिहास", "इतिहास")
add("practiceNoBookmarks", "No bookmarks to practice", "अभ्यास गर्न कुनै बुकमार्क छैन", "अभ्यास के लिए कोई बुकमार्क नहीं")
add("practiceBookmarkedPractice", "Bookmarked Practice", "बुकमार्क अभ्यास", "बुकमार्क अभ्यास")
add(
    "practiceBookmarksUnavailable",
    "{count} of {total} bookmarks could not be drilled — the server does not publish their answer options yet.",
    "{total} मध्ये {count} बुकमार्क अभ्यास गर्न सकिएन — सर्भरले तिनका विकल्प अझै प्रकाशित गरेको छैन।",
    "{total} में से {count} बुकमार्क अभ्यास नहीं किए जा सके — सर्वर ने अभी तक उनके विकल्प प्रकाशित नहीं किए।",
    ["count", "total"],
)
add("practiceDrill", "Practice Drill", "अभ्यास ड्रिल", "अभ्यास ड्रिल")
add("practiceDrillCount", "Drill: {count}", "ड्रिल: {count}", "ड्रिल: {count}", ["count"])
add("practiceNoBookmarksBody", "No bookmarks", "कुनै बुकमार्क छैन", "कोई बुकमार्क नहीं")
add(
    "practiceNoBookmarksHint",
    "Bookmark questions while you take a quiz and they will show up here for drilling later.",
    "क्विज़ खेल्दा प्रश्न बुकमार्क गर्नुहोस्, पछि तिनीहरू यहाँ ड्रिलका लागि देखिन्छन्।",
    "क्विज़ खेलते समय प्रश्न बुकमार्क करें, बाद में वे यहाँ अभ्यास के लिए दिखेंगे।",
)
add("practiceBrowseQuizzes", "Browse quizzes", "क्विज़हरू हेर्नुहोस्", "क्विज़ ब्राउज़ करें")
add("practiceBookmarkedCount", "{count} bookmarked", "{count} बुकमार्क", "{count} बुकमार्क", ["count"])
add("practiceAll", "Practice all", "सबै अभ्यास गर्नुहोस्", "सभी का अभ्यास करें")
add("practiceQuestionNumber", "Question #{number}", "प्रश्न #{number}", "प्रश्न #{number}", ["number"])
add("practiceQuestionMeta", "{meta} • difficulty {difficulty} • {points} pts", "{meta} • कठिनाई {difficulty} • {points} अंक", "{meta} • कठिनाई {difficulty} • {points} अंक", ["meta", "difficulty", "points"])
add("practiceBookmarked", "Bookmarked", "बुकमार्क गरिएको", "बुकमार्क किया गया")
add(
    "practiceLoadMoreCursor",
    "Load more (cursor)",
    "थप हेर्नुहोस् (कर्सर)",
    "और लोड करें (कर्सर)",
)
add("practiceWeakTopicsLoadFailed", "Could not load your weak topics", "तपाईंका कमजोर विषय लोड गर्न सकिएन", "आपके कमजोर विषय लोड नहीं हो सके")
add(
    "practiceWeakTopicsExplained",
    "These are worked out from your own answer history. Nothing is shown unless it is real.",
    "यी तपाईंको आफ्नै उत्तर इतिहासबाट निकालिएका हुन्। सत्य नभएसम्म केही देखाइँदैन।",
    "ये आपके अपने उत्तर इतिहास से निकाले गए हैं। जब तक सच न हो, कुछ नहीं दिखाया जाता।",
)
add("practiceNoWeakTopics", "No weak topics yet", "अहिलेसम्म कुनै कमजोर विषय छैन", "अभी तक कोई कमजोर विषय नहीं")
add(
    "practiceWeakTopicsNeedsAttempts",
    "The server needs graded attempts before it can spot weak areas. Take a quiz from the Quiz tab and check back.",
    "कमजोर क्षेत्र पहिचान्न सर्भरलाई अंकयुक्त प्रयास चाहिन्छ। क्विज़ ट्याबबाट एउटा क्विज खेल्नुहोस् र फेरि हेर्नुहोस्।",
    "कमजोर क्षेत्र पहचानने के लिए सर्वर को अंक वाले प्रयास चाहिए। क्विज़ टैब से एक क्विज़ खेलें और फिर देखें।",
)
add(
    "practiceWeakTopicsServerNote",
    "Weak topics are worked out on our servers from your answer history, so nothing here is guessed.",
    "कमजोर विषयहरू हाम्रो सर्भरले तपाईंको उत्तर इतिहासबाट निकाल्छ, त्यसैले यहाँ केही अनुमान गरिएको हुँदैन।",
    "कमजोर विषय हमारे सर्वर आपके उत्तर इतिहास से निकालते हैं, इसलिए यहाँ कुछ भी अनुमानित नहीं है।",
)
add("practiceYourWeakTopics", "Your weak topics", "तपाईंका कमजोर विषय", "आपके कमजोर विषय")
add("practiceDrillAction", "Drill", "ड्रिल गर्नुहोस्", "ड्रिल करें")
add("practiceDrillTen", "Drill 10 questions (practice mode, untimed)", "१० प्रश्न ड्रिल गर्नुहोस् (अभ्यास मोड, समयसीमा छैन)", "10 प्रश्न ड्रिल करें (अभ्यास मोड, समय-सीमित नहीं)")
add(
    "practiceUntimedNote",
    "Practice is untimed and does not affect your rank or coin balance.",
    "अभ्यासमा समयसीमा छैन र यसले तपाईंको अंक वा क्विन बदल्दैन।",
    "अभ्यास समय-सीमित नहीं है और इससे आपकी रैंक या कॉइन नहीं बदलते।",
)
add(
    "practiceSelfChallengeExplain",
    "Pick question count & difficulty — mirrors Elite Quiz self-challenge but sourced from adaptive engine.",
    "प्रश्न संख्या र कठिनाई छान्नुहोस् — Elite Quiz को आफैँ चुनौतीजस्तै, तर अनुकूली इन्जिनबाट।",
    "प्रश्नों की संख्या और कठिनाई चुनें — Elite Quiz के सेल्फ-चैलेंज जैसा, पर अनुकूली इंजन से।",
)
add("practiceQuestionCount", "Question count: {count}", "प्रश्न संख्या: {count}", "प्रश्न संख्या: {count}", ["count"])
add("practiceDifficulty", "Difficulty", "कठिनाई", "कठिनाई")
add("practiceStarting", "Starting…", "सुरु हुँदैछ…", "शुरू हो रहा है…")
add("practiceStartChallenge", "Start challenge ({count} Qs)", "चुनौती सुरु गर्नुहोस् ({count} प्रश्न)", "चुनौती शुरू करें ({count} प्रश्न)", ["count"])
add(
    "practiceResultsLabelled",
    "Results are labelled as practice, so they never count towards your rank.",
    "नतिजालाई अभ्यासका रूपमा चिन्हित गरिन्छ, त्यसैले तिनले कहिल्यै अंकमा गनिन्छन्।",
    "परिणाम अभ्यास के रूप में चिह्नित होते हैं, इसलिए वे कभी आपकी रैंक में नहीं गिने जाते।",
)
add("practiceNoHistory", "No history", "कुनै इतिहास छैन", "कोई इतिहास नहीं")
add("practiceNoHistoryBody", "Your completed practice sessions will appear here.", "तपाईंका पूरा भएका अभ्यास सत्रहरू यहाँ देखिन्छन्।", "आपके पूरे हुए अभ्यास सत्र यहाँ दिखेंगे।")
add("practiceAttemptMeta", "Attempt #{number} • {mode}", "प्रयास #{number} • {mode}", "प्रयास #{number} • {mode}", ["number", "mode"])
add(
    "practiceAttemptSummary",
    "{meta} • score {score} • {correct}✓ {wrong}✗ {skipped}– • {questions} Qs",
    "{meta} • अंक {score} • {correct}✓ {wrong}✗ {skipped}– • {questions} प्रश्न",
    "{meta} • अंक {score} • {correct}✓ {wrong}✗ {skipped}– • {questions} प्रश्न",
    ["meta", "score", "correct", "wrong", "skipped", "questions"],
)

# ── economy ─────────────────────────────────────────────────────────────────
add("economyInventory", "Inventory", "सामग्री", "सामग्री")
add("economyYourResources", "Your resources", "तपाईंका स्रोतहरू", "आपके संसाधन")
add(
    "economyResourceSummary",
    "{held} held • {catalog} catalog • {recent} recent",
    "{held} सुरक्षित • {catalog} सङ्ग्रह • {recent} हालैका",
    "{held} सहेजे • {catalog} कैटलॉग • {recent} हाल के",
    ["held", "catalog", "recent"],
)
add("economyNoResources", "No resources yet", "अहिलेसम्म कुनै स्रोत छैन", "अभी तक कोई संसाधन नहीं")
add(
    "economyResourcesExplain",
    "Resources are earned via city / economy flows and quiz rewards. They appear here when available.",
    "स्रोतहरू सिटी/अर्थव्यवस्थाको प्रवाह र क्विज़ पुरस्कारबाट कमाइन्छन्। उपलब्ध भएपछि यहाँ देखिन्छन्।",
    "संसाधन शहर/अर्थव्यवस्था के प्रवाह और क्विज़ पुरस्कारों से मिलते हैं। उपलब्ध होने पर यहाँ दिखते हैं।",
)
add("economyCatalog", "Catalog", "सङ्ग्रह", "कैटलॉग")
add("economyCatalogEmpty", "Catalog empty — server will populate material list.", "सङ्ग्रह खाली छ — सर्भरले सामग्रीको सूची भर्नेछ।", "कैटलॉग खाली है — सर्वर सामग्री की सूची भरेगा।")
add("economyRecentActivity", "Recent activity", "हालैका गतिविधि", "हाल की गतिविधि")
add("economyNoRecentActivity", "No recent activity.", "हालै कुनै गतिविधि छैन।", "हाल में कोई गतिविधि नहीं।")
add("economyDonations", "Donations", "दान", "दान")
add(
    "economyDonationsExplain",
    "Live leaderboard and feed. Coins can freeze a donor streak.",
    "प्रत्यक्ष लिडरबोर्ड र फिड। क्विनले दानकर्ताको स्ट्रिक फ्रिज गर्न सक्छ।",
    "लाइव लीडरबोर्ड और फ़ीड। कॉइन से दानकर्ता की स्ट्रीक फ्रीज़ हो सकती है।",
)
add("economyLeaderboardFeed", "Leaderboard/feed: {status}", "लिडरबोर्ड/फिड: {status}", "लीडरबोर्ड/फ़ीड: {status}", ["status"])
add("economyStreakMonths", "{name} • {months} mo streak", "{name} • {months} महिनाको स्ट्रिक", "{name} • {months} महीने की स्ट्रीक", ["name", "months"])
add("economyLiveFeed", "Live feed", "प्रत्यक्ष फिड", "लाइव फ़ीड")
add("economyDonationsEmpty", "Donation leaderboard and feed are empty.", "दानको लिडरबोर्ड र फिड खाली छन्।", "दान लीडरबोर्ड और फ़ीड खाली हैं।")
add("economySyncing", "Syncing…", "सिंक हुँदैछ…", "सिंक हो रहा है…")
add("economyLedger", "Ledger", "खाता", "बही")
add(
    "economyLedgerExplain",
    "Grouped by day. Source labels come from credits.description (not metadata.source).",
    "दिनअनुसार समूहबद्ध। स्रोतका लेबल credits.description बाट आउँछन् (metadata.source बाट होइन)।",
    "दिन के अनुसार समूहबद्ध। स्रोत लेबल credits.description से आते हैं (metadata.source से नहीं)।",
)
add("economyWhereCoinsWent", "Where your coins went", "तपाईंका क्विन कहाँ गए", "आपके कॉइन कहाँ गए")
add(
    "economyPeriodSummary",
    "Last {days} days • earned {earned} • spent {spent}",
    "गत {days} दिन • कमाइ {earned} • खर्च {spent}",
    "पिछले {days} दिन • कमाए {earned} • खर्च {spent}",
    ["days", "earned", "spent"],
)
add("economyNoActivity", "No coin activity in this period.", "यो अवधिमा कुनै क्विन गतिविधि छैन।", "इस अवधि में कोई कॉइन गतिविधि नहीं।")
add("economyHowYouEarn", "How you earn", "तपाईं कसरी कमाउनुहुन्छ", "आप कैसे कमाते हैं")
add(
    "economyMintingExplain",
    "Coins are credited after each graded quiz and server-side daily actions. They are never minted on your device, so your balance cannot drift.",
    "क्विन हरेक अंकयुक्त क्विज़ र सर्भरका दैनिक कार्यपछि जम्मा हुन्छन्। तिनीहरू यन्त्रमा कहिल्यै बन्दैनन्, त्यसैले तपाईंको ब्यालेन्स बिग्रिँदैन।",
    "कॉइन हर अंक वाले क्विज़ और सर्वर के दैनिक कार्यों के बाद जमा होते हैं। वे कभी आपके डिवाइस पर नहीं बनते, इसलिए आपका बैलेंस नहीं बिगड़ता।",
)
add("economyNoTransactions", "No transactions yet", "अहिलेसम्म कुनै कारोबार छैन", "अभी तक कोई लेनदेन नहीं")
add(
    "economyNoTransactionsBody",
    "Complete a quiz to earn coins. Every credit is recorded on our servers.",
    "क्विन कमाउन एउटा क्विज़ पूरा गर्नुहोस्। हरेक जम्मा हाम्रो सर्भरमा दर्ज हुन्छ।",
    "कॉइन कमाने के लिए एक क्विज़ पूरा करें। हर जमा हमारे सर्वर पर दर्ज होता है।",
)
add("economyTitle", "Economy", "अर्थव्यवस्था", "अर्थव्यवस्था")
add("economyXpTotal", "{xp} XP total", "जम्मा {xp} XP", "कुल {xp} XP", ["xp"])
add(
    "economyLiveExplain",
    "Balance, ledger, shop and store are all live. Coins are minted server-side when a graded attempt completes.",
    "ब्यालेन्स, खाता, शप र स्टोर सबै प्रत्यक्ष छन्। अंकयुक्त प्रयास पूरा भएपछि क्विन सर्भरमा बन्दैनन्।",
    "बैलेंस, बही, शॉप और स्टोर सब लाइव हैं। अंक वाला प्रयास पूरा होने पर कॉइन सर्वर पर बनते हैं।",
)
add("economyWalletTile", "Wallet - balance + ledger by day", "वालेट - ब्यालेन्स + दिनअनुसार खाता", "वॉलेट - बैलेंस + दिन के अनुसार बही")
add("economyWalletTileSub", "Balance, lifetime totals and your coin history", "ब्यालेन्स, जीवनभरका जम्मा र तपाईंको क्विन इतिहास", "बैलेंस, जीवनभर के कुल और आपका कॉइन इतिहास")
add("economyShopTile", "Coin Shop - resources & bundles", "क्विन शप - स्रोत र बन्डल", "कॉइन शॉप - संसाधन और बंडल")
add("economyShopTileSub", "Spend coins on materials and bundles", "सामग्री र बन्डलमा क्विन खर्च्नुहोस्", "सामग्री और बंडल पर कॉइन खर्चें")
add("economyInventoryTile", "Inventory — resources + donations", "सामग्री - स्रोत + दान", "सामग्री - संसाधन + दान")
add("economyInventoryTileSub", "8 materials + catalog + live donations feed/leaderboard", "८ सामग्री + सङ्ग्रह + प्रत्यक्ष दान फिड/लिडरबोर्ड", "8 सामग्री + कैटलॉग + लाइव दान फ़ीड/लीडरबोर्ड")
add("economyStoreTile", "Premium Store - assets & skins", "प्रिमियम स्टोर - एसेट र स्किन", "प्रीमियम स्टोर - एसेट और स्किन")
add("economyStoreTileSub", "Buy frames, themes, badges and avatars", "फ्रेम, थिम, ब्याज र अवतार किन्नुहोस्", "फ़्रेम, थीम, बैज और अवतार खरीदें")
add("economyWardrobeTile", "Wardrobe - equip", "वार्डरोब - लगाउनुहोस्", "वॉर्डरोब - लगाएं")
add("economyWardrobeTileSub", "Equip or clear the assets you own", "आफूले भएका एसेट लगाउनुहोस् वा हटाउनुहोस्", "अपने एसेट लगाएं या हटाएं")
add("economyShopTitle", "Coin Shop", "क्विन शप", "कॉइन शॉप")
add("economyNothingForSale", "Nothing for sale yet", "अहिलेसम्म बिक्रीका लागि केही छैन", "अभी तक बिक्री के लिए कुछ नहीं")
add(
    "economyShopEmpty",
    "The shop has no items published on the server right now.",
    "सर्भरमा अहिले शपका कुनै वस्तु प्रकाशित छैनन्।",
    "सर्वर पर अभी शॉप की कोई वस्तु प्रकाशित नहीं है।",
)
add("economyBundles", "Bundles", "बन्डल", "बंडल")
add("economyMaterials", "Materials", "सामग्री", "सामग्री")
add(
    "economyPurchaseSafe",
    "If a purchase does not go through, retrying is safe — you are never charged twice.",
    "खरिद नभए पुनः प्रयास गर्न सुरक्षित छ — दुब्बे तिरोस् हुँदैन।",
    "खरीद सफल नहीं हुई तो फिर से कोशिश करना सुरक्षित है — दोबारा शुल्क नहीं लगेगा।",
)
add("economySellsBackFor", "sells back for {coins}", "{coins} मा फिर्ता बिक्छ", "{coins} में वापस बिकता है", ["coins"])
add("economySave", "save {coins}", "{coins} बचत", "{coins} की बचत", ["coins"])

# ── library ─────────────────────────────────────────────────────────────────
add("libraryUnlockedCoins", "Unlocked! Coins spent: {coins}", "खुल्यो! खर्च भएको क्विन: {coins}", "अनलॉक हो गया! खर्च किए गए कॉइन: {coins}", ["coins"])
add("libraryDownloadStarted", "Download started — opening browser", "डाउनलोड सुरु भयो — ब्राउजर खुल्दै", "डाउनलोड शुरू हुआ — ब्राउज़र खुल रहा है")
add("libraryDownloadUrl", "Download URL: {url}", "डाउनलोड URL: {url}", "डाउनलोड URL: {url}", ["url"])
add("libraryRatingRange", "Rating must be 1-5", "रेटिङ १-५ बीच हुनुपर्छ", "रेटिंग 1-5 के बीच होनी चाहिए")
add("libraryReviewSubmitted", "Review submitted", "समीक्षा पेश भयो", "समीक्षा जमा हुई")
add("libraryAbout", "About", "बारेमा", "परिचय")
add("libraryReviews", "Reviews", "समीक्षाहरू", "समीक्षाएं")
add(
    "libraryNoReviews",
    "No reviews yet — be the first to review after unlocking!",
    "अहिलेसम्म कुनै समीक्षा छैन — अनलोक गरेपछि पहिलो समीक्षा गर्नुहोस्!",
    "अभी तक कोई समीक्षा नहीं — अनलॉक करने के बाद पहली समीक्षा करें!",
)
add("libraryLoadMoreReviews", "Load more reviews", "थप समीक्षा हेर्नुहोस्", "और समीक्षाएं लोड करें")
add(
    "librarySignedUrls",
    "Download URLs are signed and short-lived. If a download fails, tap Download again to get a fresh URL. Respect library-api-download throttle.",
    "डाउनलोड URL हस्ताक्षरित र छोटो अवधिका हुन्छन्। डाउनलोड असफल भए फेरि डाउनलोड थिच्नुहोस्। library-api-download को सीमा मान्नुहोस्।",
    "डाउनलोड URL हस्ताक्षरित और अल्पकालिक होते हैं। डाउनलोड विफल हो तो फिर से डाउनलोड दबाएं। library-api-download की सीमा मानें।",
)
add("libraryFree", "FREE", "निःशुल्क", "मुफ़्त")
add("libraryCoinsLabel", "{count} COINS", "{count} क्विन", "{count} कॉइन", ["count"])
add("libraryFeatured", "Featured", "विशेष", "विशेष")
add("libraryByUploader", "by {name}", "{name} द्वारा", "{name} द्वारा", ["name"])
add("libraryUnlockedFor", "Unlocked • {coins} coins", "खुल्यो • {coins} क्विन", "अनलॉक • {coins} कॉइन", ["coins"])
add("libraryUnlocking", "Unlocking…", "खोल्दै…", "अनलॉक हो रहा है…")
add("libraryGettingLink", "Getting link…", "लिंक खोज्दै…", "लिंक ला रहे हैं…")
add("libraryDownload", "Download", "डाउनलोड", "डाउनलोड")
add(
    "libraryUnlockNote",
    "Unlocking is charged to your coin balance once, even if the tap does not register the first time. You need to unlock a file before you can download it.",
    "अनलोक गर्दा तपाईंको क्विन ब्यालेन्सबाट एक पटक मात्र काटिन्छ, पहिलो थिचाइ नभए पनि। डाउनलोड गर्नुअघि फाइल अनलोक गर्नुपर्छ।",
    "अनलॉक करने पर आपके कॉइन बैलेंस से एक बार ही कटौती होती है, पहली बार टैप न हो तो भी। डाउनलोड से पहले फ़ाइल अनलॉक करनी होगी।",
)
add("libraryReviewsCount", "{count} reviews", "{count} समीक्षा", "{count} समीक्षाएं", ["count"])
add("libraryDownloads", "downloads", "डाउनलोड", "डाउनलोड")
add("libraryAccess", "access", "पहुँच", "पहुँच")
add("libraryWriteReview", "Write a review (must unlock first)", "समीक्षा लेख्नुहोस् (पहिले अनलोक गर्नुपर्छ)", "समीक्षा लिखें (पहले अनलॉक करना होगा)")
add("libraryCommentOptional", "Comment (optional)", "टिप्पणी (वैकल्पिक)", "टिप्पणी (वैकल्पिक)")
add("librarySubmitting", "Submitting…", "पेश गर्दै…", "जमा हो रहा है…")
add("librarySubmitReview", "Submit review", "समीक्षा पेश गर्नुहोस्", "समीक्षा जमा करें")
add(
    "libraryReviewVerified",
    "Reviews are verified if you have downloaded/unlocked the file.",
    "तपाईंले फाइल डाउनलोड/अनलोक गरेको भए समीक्षा प्रमाणित हुन्छ।",
    "आपने फ़ाइल डाउनलोड/अनलॉक की है तो समीक्षा सत्यापित होती है।",
)
add("libraryVerified", "verified", "प्रमाणित", "सत्यापित")
add("librarySearchHint", "Search files, categories…", "फाइल, श्रेणी खोज्नुहोस्…", "फ़ाइल, श्रेणी खोजें…")
add(
    "libraryTrendingFailed",
    "Could not load the trending files.\n{reason}",
    "प्रचलित फाइलहरू लोड गर्न सकिएन।\n{reason}",
    "ट्रेंडिंग फ़ाइलें लोड नहीं हो सकीं।\n{reason}",
    ["reason"],
)
add("libraryTrending", "Trending", "प्रचलित", "ट्रेंडिंग")
add(
    "libraryRecommendedFailed",
    "Could not load your recommendations.\n{reason}",
    "तपाईंका सुझावहरू लोड गर्न सकिएन।\n{reason}",
    "आपके सुझाव लोड नहीं हो सके।\n{reason}",
    ["reason"],
)
add("libraryRecommendedForYou", "Recommended for you", "तपाईंका लागि सुझाव", "आपके लिए सुझाव")
add("libraryFiles", "Files", "फाइलहरू", "फ़ाइलें")
add("libraryTotalCount", "{count} total", "जम्मा {count}", "कुल {count}", ["count"])
add("libraryNoFiles", "No files yet", "अहिलेसम्म कुनै फाइल छैन", "अभी तक कोई फ़ाइल नहीं")
add("libraryNoResults", "No results for \"{query}\"", "\"{query}\" का कुनै नतिजा छैन", "\"{query}\" का कोई परिणाम नहीं", ["query"])
add(
    "libraryNoFilesBody",
    "Library files will appear here once published and approved on the server.",
    "सर्भरमा प्रकाशित र स्वीकृत भएपछि लाइब्रेरीका फाइलहरू यहाँ देखिन्छन्।",
    "सर्वर पर प्रकाशित और स्वीकृत होने के बाद लाइब्रेरी की फ़ाइलें यहाँ दिखेंगी।",
)
add("libraryTryDifferentSearch", "Try a different search term or clear filters.", "अर्को शब्द खोज्नुहोस् वा फिल्टर हटाउनुहोस्।", "कोई दूसरा शब्द खोजें या फ़िल्टर हटाएं।")
add("libraryClearSearch", "Clear search", "खोजी हटाउनुहोस्", "खोज साफ़ करें")
add("libraryNoCategories", "No categories published", "कुनै श्रेणी प्रकाशित छैन", "कोई श्रेणी प्रकाशित नहीं")

# ── shared ──────────────────────────────────────────────────────────────────
# One key per English string, however many screens say it. The rewrite
# matches on the text, so a second key with the same text would be
# ambiguous.
add("commonLoadMore", "Load more", "थप हेर्नुहोस्", "और लोड करें")
add("commonLeaderboard", "Leaderboard", "लिडरबोर्ड", "लीडरबोर्ड")
add("commonWallet", "Wallet", "वालेट", "वॉलेट")
add("commonLibrary", "Library", "लाइब्रेरी", "लाइब्रेरी")

# ── the practice session ────────────────────────────────────────────────────
add("practiceDrillComplete", "Drill complete", "ड्रिल पूरा भयो", "ड्रिल पूरा हुआ")
add(
    "practiceDoesNotAffect",
    "Practice — does not affect rank, XP or streak",
    "अभ्यास — अंक, XP वा स्ट्रिकलाई असर गर्दैन",
    "अभ्यास — रैंक, XP या स्ट्रीक को प्रभावित नहीं करता",
)
add(
    "practiceAnsweredSkipped",
    "{answered} answered • {skipped} skipped",
    "{answered} उत्तर दिइयो • {skipped} छाडियो",
    "{answered} उत्तर दिए • {skipped} छोड़े",
    ["answered", "skipped"],
)
add("practiceScore", "Score {score}", "अंक {score}", "अंक {score}", ["score"])
add("practiceGradedByServer", "Graded by the server", "सर्भरद्वारा अंकित", "सर्वर द्वारा अंकित")
add(
    "practiceCorrectWrongSkipped",
    "{correct} correct • {wrong} wrong • {skipped} skipped",
    "{correct} सही • {wrong} गलत • {skipped} छाडिएको",
    "{correct} सही • {wrong} गलत • {skipped} छोड़े",
    ["correct", "wrong", "skipped"],
)
add(
    "practiceGradingFailed",
    "The server could not grade this drill: {reason}",
    "सर्भरले यो ड्रिल अंकित गर्न सकेन: {reason}",
    "सर्वर यह ड्रिल अंकित नहीं कर सका: {reason}",
    ["reason"],
)
add(
    "practiceReviewPassNote",
    "This was a review pass. No attempt was created, so there is no score to show.",
    "यो पुनरावलोकन थियो। कुनै प्रयास बनाइएको छैन, त्यसैले देखाउनुपर्ने अंक छैन।",
    "यह एक दोहराव था। कोई प्रयास नहीं बनाया गया, इसलिए दिखाने कोई अंक नहीं है।",
)
add("practiceNoQuestionsInSet", "No questions in this set", "यस सेटमा कुनै प्रश्न छैन", "इस सेट में कोई प्रश्न नहीं")
add("practiceQuestionCounter", "Q {current}/{total}", "प्रश्न {current}/{total}", "प्रश्न {current}/{total}", ["current", "total"])
add("practiceUntimedPractice", "Untimed • Practice", "समयसीमा छैन • अभ्यास", "समय-सीमित नहीं • अभ्यास")
add("practiceDifficultyLabel", "Difficulty: {difficulty}", "कठिनाई: {difficulty}", "कठिनाई: {difficulty}", ["difficulty"])
add(
    "practiceNoOptionsNotice",
    "The server sent this question without answer options, so it cannot be drilled here. Try the graded Quiz tab, which loads a full session.",
    "सर्भरले यो प्रश्न विकल्पबिना पठायो, त्यसैले यहाँ ड्रिल गर्न सकिँदैन। अंकयुक्त क्विज़ ट्याब प्रयास गर्नुहोस्, जसले पूरै सत्र लोड गर्छ।",
    "सर्वर ने यह प्रश्न विकल्पों के बिना भेजा, इसलिए यहाँ ड्रिल नहीं किया जा सकता। अंक वाला क्विज़ टैब आज़माएं, जो पूरा सत्र लोड करता है।",
)
add(
    "practiceAnswerSentNotice",
    "Answer sent to the server. It grades the attempt — this screen never guesses a score.",
    "उत्तर सर्भरमा पठाइयो। सर्भरले प्रयास अंकित गर्छ — यो स्क्रिनले कहिल्यै अंक अनुमान गर्दैन।",
    "उत्तर सर्वर को भेजा गया। सर्वर प्रयास को अंकित करता है — यह स्क्रीन कभी अंक का अनुमान नहीं लगाती।",
)
add("practicePrev", "Prev", "अघिल्लो", "पिछला")
add("practiceGrading", "Grading…", "अंक गरिँदै…", "अंक लगा रहे हैं…")
add(
    "practiceNoEffectNote",
    "Practice is untimed and carries no score, XP, coins or streak effect.",
    "अभ्यासमा समयसीमा छैन र यसले अंक, XP, क्विन वा स्ट्रिकमा कुनै असर गर्दैन।",
    "अभ्यास समय-सीमित नहीं है और इसका अंक, XP, कॉइन या स्ट्रीक पर कोई प्रभाव नहीं पड़ता।",
)

# ── live events ─────────────────────────────────────────────────────────────
add("liveEventNotFound", "Live event not found", "प्रत्यक्ष कार्यक्रम भेटिएन", "लाइव कार्यक्रम नहीं मिला")
add(
    "liveEventParticipant",
    "Participant #{number} • {status} • Score {score}",
    "सहभागी #{number} • {status} • अंक {score}",
    "प्रतिभागी #{number} • {status} • अंक {score}",
    ["number", "status", "score"],
)
add("liveEventSnapshot", "Snapshot", "स्न्यापसट", "स्नैपशॉट")
add(
    "liveEventNoSnapshot",
    "No snapshot yet — register and check in to load current question.",
    "अहिलेसम्म स्न्यापसट छैन — दर्ता गरेर चेक-इन गर्नुहोस्, हालको प्रश्न आउनेछ।",
    "अभी तक स्नैपशॉट नहीं — रजिस्टर करके चेक-इन करें, मौजूदा प्रश्न आएगा।",
)
add("liveEventAnswer", "Answer", "उत्तर", "उत्तर")
add("liveEventQuestion", "Question", "प्रश्न", "प्रश्न")
add("liveEventQIndex", "Q index", "प्रश्न क्रमाङ्क", "प्रश्न क्रमांक")
add("liveEventSubmitAnswer", "Submit Answer", "उत्तर पेश गर्नुहोस्", "उत्तर जमा करें")
add("liveEventNoLeaderboard", "No leaderboard yet.", "अहिलेसम्म लिडरबोर्ड छैन।", "अभी तक कोई लीडरबोर्ड नहीं।")
add("liveEventRegistered", "Registered!", "दर्ता भयो!", "रजिस्टर हो गया!")
add("liveEventRegisterFailed", "Register failed", "दर्ता असफल", "रजिस्टर करना विफल")
add("liveEventUnregistered", "Unregistered", "दर्ता रद्द", "रजिस्टर हटाया")
add("liveEventUnregisterFailed", "Unregister failed", "दर्ता रद्द गर्न असफल", "रजिस्टर हटाना विफल")
add("liveEventCheckedIn", "Checked in!", "चेक-इन भयो!", "चेक-इन हो गया!")
add("liveEventCheckInFailed", "Check-in failed", "चेक-इन असफल", "चेक-इन विफल")
add("liveEventEnterAnswer", "Enter an answer", "उत्तर लेख्नुहोस्", "उत्तर दर्ज करें")
add(
    "liveEventAnswerRecorded",
    "Answer recorded — score {score}",
    "उत्तर दर्ता भयो — अंक {score}",
    "उत्तर दर्ज हुआ — अंक {score}",
    ["score"],
)
add(
    "liveEventQuestionsEach",
    "{questions} Qs • {seconds}s each",
    "{questions} प्रश्न • प्रत्येक {seconds}s",
    "{questions} प्रश्न • प्रत्येक {seconds}s",
    ["questions", "seconds"],
)
add("liveEventActive", "{count} active", "{count} सक्रिय", "{count} सक्रिय", ["count"])
add("liveEventWaitlisted", "{count} waitlisted", "{count} प्रतिक्षामा", "{count} प्रतीक्षा में", ["count"])
add(
    "liveEventStarts",
    "Starts {date} {hour}:{minute}",
    "{date} {hour}:{minute} मा सुरु",
    "{date} {hour}:{minute} पर शुरू",
    ["date", "hour", "minute"],
)
add("liveEventEnds", "Ends {date}", "{date} मा समाप्त", "{date} पर समाप्त", ["date"])
add("liveEventEntryFee", "{coins} entry", "{coins} प्रवेश शुल्क", "{coins} प्रवेश शुल्क", ["coins"])
add("liveEventPrize", "{coins} prize", "{coins} पुरस्कार", "{coins} पुरस्कार", ["coins"])
add("liveEventLeave", "Leave", "छोड्नुहोस्", "छोड़ें")
add("liveEventCheckIn", "Check-in", "चेक-इन", "चेक-इन")
add(
    "liveEventScoreMeta",
    "Score {score} • {correct}/{total}",
    "अंक {score} • {correct}/{total}",
    "अंक {score} • {correct}/{total}",
    ["score", "correct", "total"],
)
add(
    "liveEventQuestionPoints",
    "Q{number} • {points} pts",
    "प्रश्न{number} • {points} अंक",
    "प्रश्न{number} • {points} अंक",
    ["number", "points"],
)
add(
    "liveEventRemaining",
    "Remaining: {seconds}s • Locks at {locks}",
    "बाँकी: {seconds}s • {locks} मा बन्द",
    "शेष: {seconds}s • {locks} पर बंद",
    ["seconds", "locks"],
)
add("liveEventWaitingForHost", "No current question — waiting for host.", "हालको प्रश्न छैन — आयोजकको प्रतीक्षा।", "मौजूदा प्रश्न नहीं — आयोजक की प्रतीक्षा।")
add("liveEventRawKeys", "Raw keys: {keys}", "कच्चा कुञ्जी: {keys}", "कच्ची कुंजियां: {keys}", ["keys"])

# ── coaching ────────────────────────────────────────────────────────────────
add("coachingTutorChat", "Tutor chat", "ट्युटर कुराकानी", "ट्यूटर चैट")
add("coachingStudyPlan", "Study plan", "अध्ययन योजना", "अध्ययन योजना")
add(
    "coachingTutorOnboarding",
    "Tutor onboarding",
    "ट्युटर सुरुवाती",
    "ट्यूटर ऑनबोर्डिंग",
)
add(
    "coachingGoalIdHint",
    "Goal ID for readiness (e.g., psc-civil)",
    "तयारीका लागि लक्ष्य ID (जस्तै: psc-civil)",
    "तैयारी के लिए लक्ष्य ID (जैसे: psc-civil)",
)
add("coachingLoad", "Load", "लोड गर्नुहोस्", "लोड करें")
add(
    "coachingNoData",
    "No coaching data yet — complete onboarding or chat with tutor to seed.",
    "अहिलेसम्म कुनै कोचिङ डाटा छैन — सुरुवाती पूरा गर्नुहोस् वा ट्युटरसँग कुराकानी गर्नुहोस्।",
    "अभी तक कोई कोचिंग डेटा नहीं — ऑनबोर्डिंग पूरा करें या ट्यूटर से चैट करें।",
)
add(
    "coachingPartial",
    "Some coaching surfaces are temporarily unavailable — showing available data.",
    "केही कोचिङ स्क्रिन अस्थायी रूपमा उपलब्ध छैनन् — उपलब्ध डाटा देखाइदैछौं।",
    "कुछ कोचिंग स्क्रीन अस्थायी रूप से उपलब्ध नहीं — उपलब्ध डेटा दिखा रहे हैं।",
)
add("coachingNoReadinessForGoal", "Readiness: no data for this goal yet.", "तयारी: यो लक्ष्यका लागि अहिलेसम्म डाटा छैन।", "तैयारी: इस लक्ष्य के लिए अभी तक डेटा नहीं।")
add("coachingAskTutor", "Ask tutor", "ट्युटरलाई सोध्नुहोस्", "ट्यूटर से पूछें")
add(
    "coachingOnboarding",
    "Onboarding",
    "सुरुवाती सुरु गर्नुहोस्",
    "ऑनबोर्डिंग शुरू करें",
)
add(
    "coachingReadinessExplained",
    "Readiness is worked out from your goals, tracks and tutor activity. Some sections stay hidden until you use them.",
    "तयारी तपाईंका लक्ष्य, ट्र्याक र ट्युटर गतिविधिबाट निकालिन्छ। केही खण्ड प्रयोग नगरेसम्म लुकाइन्छन्।",
    "तैयारी आपके लक्ष्य, ट्रैक और ट्यूटर गतिविधि से निकाली जाती है। कुछ हिस्से उपयोग करने तक छिपे रहते हैं।",
)
add("coachingReadiness", "Readiness", "तयारी", "तैयारी")
add("coachingFocusNext", "Focus next:", "अर्को केन्द्रमा:", "अगला ध्यान दें:")
add("coachingNoReadiness", "No readiness yet — attempt a few quizzes under this goal.", "अहिलेसम्म तयारी छैन — यो लक्ष्य अन्तर्गत केही क्विज़ खेल्नुहोस्।", "अभी तक तैयारी नहीं — इस लक्ष्य के तहत कुछ क्विज़ खेलें।")
add("coachingGoalLabel", "Goal {goal}", "लक्ष्य {goal}", "लक्ष्य {goal}", ["goal"])
add("coachingMore", "+ {count} more", "+ {count} थप", "+ {count} और", ["count"])
add("coachingNoTasksToday", "No tasks today", "आज कुनै काम छैन", "आज कोई काम नहीं")
add("coachingConfidence", "Confidence {confidence}%", "विश्वास {confidence}%", "विश्वास {confidence}%", ["confidence"])
add("coachingLearningTracks", "Learning tracks", "सिकाइका ट्र्याक", "सीखने के ट्रैक")
add("coachingThisWeek", "This week", "यो हप्ता", "इस सप्ताह")
add(
    "coachingWeekTasks",
    "{done}/{total} tasks • avg {average}",
    "{done}/{total} काम • औसत {average}",
    "{done}/{total} काम • औसत {average}",
    ["done", "total", "average"],
)
add("coachingNoRevisions", "No revisions due", "कुनै दोहोराइ बाँकी छैन", "कोई दोहराव बाकी नहीं")
add("coachingRevisionsDue", "{count} revisions due", "{count} दोहोराइ बाँकी", "{count} दोहराव बाकी", ["count"])

# ── social ──────────────────────────────────────────────────────────────────
add("socialInviteFriends", "Invite friends", "साथीहरूलाई आमन्त्रित गर्नुहोस्", "दोस्तों को बुलाएं")
add("socialReferralUnavailable", "Referral information is unavailable right now.", "रेफरल जानकारी अहिले उपलब्ध छैन।", "रेफ़रल जानकारी अभी उपलब्ध नहीं है।")
add("socialEarnCoins", "Earn {coins} coins", "{coins} क्विन कमाउनुहोस्", "{coins} कॉइन कमाएं", ["coins"])
add("socialNo", "No", "होइन", "नहीं")
add("socialYourInviteCode", "Your invite code", "तपाईंको निमन्त्रणा कोड", "आपका आमंत्रण कोड")
add("socialShareInviteLink", "Share invite link", "निमन्त्रणा लिंक साझेदार गर्नुहोस्", "आमंत्रण लिंक साझा करें")
add("socialCopyCode", "Copy code", "कोड प्रतिलिपि गर्नुहोस्", "कोड कॉपी करें")
add("socialRewards", "Rewards", "पुरस्कार", "पुरस्कार")
add("socialRewardPerSignup", "You earn per friend who signs up", "दर्ता गर्ने हरेक साथीका लागि तपाईंले कमाउनुहुन्छ", "हर दाखिल करने दोस्त के लिए आपको इनाम")
add("socialTheyEarn", "They earn when they sign up", "दर्ता गर्दा उनले पनि कमाउँछन्", "दाखिल करते ही वे भी कमाते हैं")
add("socialBonusFirstQuiz", "Bonus when they finish their first quiz", "उनको पहिलो क्विज़ पूरा भएपछि बोनस", "उनका पहले क्विज़ के बाद बोनस")
add("socialYourReferrals", "Your referrals", "तपाईंका रेफरल", "आपके रेफ़रल")
add("socialInvited", "invited", "आमन्त्रित", "बुलाए")
add("socialRewarded", "rewarded", "पुरस्कृत", "इनाम पाए")
add("socialCoinsEarned", "coins earned", "क्विन कमाए", "कॉइन कमाए")
add("socialNoReferralsYet", "No one has used your code yet.", "अहिलेसम्म कसैले तपाईंको कोड प्रयोग गरेको छैन।", "अभी तक किसी ने आपका कोड इस्तेमाल नहीं किया।")
add("socialRewardPaid", "Reward paid: {coins} coins", "पुरस्कार भुक्तानी: {coins} क्विन", "इनाम भुगतान: {coins} कॉइन", ["coins"])
add("socialStatus", "Status: {status}", "स्थिति: {status}", "स्थिति: {status}", ["status"])
add("socialGotCode", "Got a code from a friend?", "साथीबाट कोड पाउनुभयो?", "दोस्त से कोड मिला?")
add("socialReferralCode", "Referral code", "रेफरल कोड", "रेफ़रल कोड")
add("socialApplyCode", "Apply code", "कोड लागू गर्नुहोस्", "कोड लागू करें")
add("socialShareSheetFailed", "Could not open the share sheet", "साझेदारी पत्रक खोल्न सकिएन", "शेयर शीट नहीं खुल सका")
add("socialCodeCopied", "Code copied", "कोड प्रतिलिपि भयो", "कोड कॉपी हो गया")

# ── shared challenge ────────────────────────────────────────────────────────
add("socialSharedChallenge", "Shared challenge", "साझेदार चुनौती", "साझा चुनौती")
add("socialSomeoneShared", "Someone shared a challenge with you", "कसैले तपाईंसँग चुनौती साझेदार गर्यो", "किसी ने आपके साथ चुनौती साझा की")
add("socialSharedBy", "Shared by {name}", "{name} ले साझेदार गर्यो", "{name} ने साझा किया", ["name"])
add("socialLinkExpired", "This link has expired.", "यो लिंकको म्याद सकियो।", "इस लिंक की मियाद समाप्त हो गई।")
add("socialNoPlayableChallenge", "No playable challenge here", "यहाँ खेल्न मिल्ने चुनौती छैन", "यहाँ कोई खेलने योग्य चुनौती नहीं")
add(
    "socialNotPlayable",
    "This link does not offer a playable challenge. You can still browse the public catalogue.",
    "यो लिंकले खेल्न मिल्ने चुनौती दिँदैन। तपाईं सार्वजनिक सङ्ग्रह हेर्न सक्नुहुन्छ।",
    "यह लिंक कोई खेलने योग्य चुनौती नहीं देता। आप सार्वजनिक कैटलॉग देख सकते हैं।",
)
add("socialPlayChallenge", "Play the challenge", "चुनौती खेल्नुहोस्", "चुनौती खेलें")
add(
    "socialGuestNeverAwards",
    "A guest challenge never awards coins, XP or streak. Create a free account to keep your progress.",
    "अतिथिको चुनौतीले कहिल्यै क्विन, XP वा स्ट्रिक दिँदैन। आफ्नो प्रगति राख्न निःशुल्क खाता खोल्नुहोस्।",
    "अतिथि चुनौती कभी कॉइन, XP या स्ट्रीक नहीं देती। अपनी प्रगति रखने के लिए मुफ़्त खाता बनाएं।",
)
add("socialChallengeNoQuestions", "This challenge has no questions", "यो चुनौतीमा कुनै प्रश्न छैन", "इस चुनौती में कोई प्रश्न नहीं")
add(
    "socialChallengeEmpty",
    "The server opened the attempt without sending any questions, so there is nothing to play.",
    "सर्भरले कुनै प्रश्न नपठाई प्रयास सुरु गर्‍यो, त्यसैले खेल्नुपर्ने केही छैन।",
    "सर्वर ने बिना कोई प्रश्न भेजे प्रयास शुरू किया, इसलिए खेलने को कुछ नहीं है।",
)
add(
    "socialQuestionOf",
    "Question {current} of {total}",
    "{total} मध्येको {current} प्रश्न",
    "{total} में से {current} प्रश्न",
    ["current", "total"],
)
add("socialCorrect", "Correct.", "सही।", "सही।")
add("socialNotThisTime", "Not this time — the server has marked it.", "यो पटक होइन — सर्भरले यसरी चिन्हित गरेको छ।", "इस बार नहीं — सर्वर ने ऐसा चिह्नित किया है।")
add("socialSubmitAnswer", "Submit answer", "उत्तर पेश गर्नुहोस्", "उत्तर जमा करें")
add("socialFinish", "Finish", "समाप्त", "समाप्त")
add("socialNext", "Next", "अर्को", "अगला")
add("socialChallengeComplete", "Challenge complete", "चुनौती पूरा भयो", "चुनौती पूरी हुई")
add("socialYouScored", "You scored {score}", "तपाईंले {score} अंक गर्नुभयो", "आपने {score} अंक किए", ["score"])
add(
    "socialChallengeSummary",
    "{correct} correct • {wrong} wrong • {skipped} skipped • {questions} questions",
    "{correct} सही • {wrong} गलत • {skipped} छाडिएको • {questions} प्रश्न",
    "{correct} सही • {wrong} गलत • {skipped} छोड़े • {questions} प्रश्न",
    ["correct", "wrong", "skipped", "questions"],
)
add("socialGuestChallengeNote", "A guest challenge never awards coins, XP or streak.", "अतिथिको चुनौतीले कहिल्यै क्विन, XP वा स्ट्रिक दिँदैन।", "अतिथि चुनौती कभी कॉइन, XP या स्ट्रीक नहीं देती।")
add(
    "socialNiceOne",
    "Nice one — that was {name}'s challenge. A guest challenge never awards coins, XP or streak.",
    "राम्रो — यो {name} को चुनौती थियो। अतिथिको चुनौतीले कहिल्यै क्विन, XP वा स्ट्रिक दिँदैन।",
    "बढ़िया — यह {name} की चुनौती थी। अतिथि चुनौती कभी कॉइन, XP या स्ट्रीक नहीं देती।",
    ["name"],
)
add("socialCreateAccount", "Create a free account", "निःशुल्क खाता खोल्नुहोस्", "मुफ़्त खाता बनाएं")
add("socialBrowseSamples", "Browse sample questions", "नमुना प्रश्नहरू हेर्नुहोस्", "नमूना प्रश्न देखें")

# ── contests ────────────────────────────────────────────────────────────────
add("contestNotFound", "Contest not found", "प्रतियोगिता भेटिएन", "प्रतियोगिता नहीं मिली")
add(
    "contestAttemptStarted",
    "Attempt #{number} started. Expires: {expires}",
    "प्रयास #{number} सुरु भयो। म्याद: {expires}",
    "प्रयास #{number} शुरू हुआ। मियाद: {expires}",
    ["number", "expires"],
)
add("contestNoLeaderboard", "No leaderboard entries yet — be the first!", "अहिलेसम्म लिडरबोर्डमा कुनै प्रविष्टि छैन — पहिलो बन्नुहोस्!", "अभी तक लीडरबोर्ड में कोई प्रविष्टि नहीं — पहले बनें!")
add(
    "contestGeneratedMeta",
    "Generated: {generated} • Refresh budget: {budget} • {mode}",
    "बनाइएको: {generated} • ताजा बनाउने बजट: {budget} • {mode}",
    "बनाया: {generated} • रीफ़्रेश बजट: {budget} • {mode}",
    ["generated", "budget", "mode"],
)
add("contestRecap", "Recap", "समीक्षा", "समीक्षा")
add("contestWinners", "Winners", "विजेता", "विजेता")
add("contestRawStats", "Raw stats: {count} keys", "कच्चा तथ्य: {count} कुञ्जी", "कच्चे आँकड़े: {count} कुंजियां", ["count"])
add("contestRecapPending", "Recap available after contest ends.", "प्रतियोगिता सकिएपछि समीक्षा उपलब्ध हुन्छ।", "प्रतियोगिता समाप्त होने के बाद समीक्षा उपलब्ध होगी।")
add("contestJoined", "Joined contest!", "प्रतियोगितामा सामेल भयो!", "प्रतियोगिता में शामिल हो गए!")
add("contestJoinFailed", "Join failed", "सामेल हुन असफल", "शामिल होना विफल")
add("contestLeft", "Left contest", "प्रतियोगिता छोडियो", "प्रतियोगिता छोड़ दी")
add("contestLeaveFailed", "Leave failed", "छोड्न असफल", "छोड़ना विफल")
add("contestRegisteredBadge", "REGISTERED", "दर्ता भयो", "रजिस्टर्ड")
add("contestMax", "Max {count}", "बढीमा {count}", "अधिकतम {count}", ["count"])
add("contestStarts", "Starts {date}", "{date} मा सुरु", "{date} पर शुरू", ["date"])
add("contestJoinFree", "Join (Free)", "सामेल हुनुहोस् (निःशुल्क)", "शामिल हों (मुफ़्त)")
add(
    "contestJoinCoins",
    "Join ({coins} coins)",
    "सामेल हुनुहोस् ({coins} क्विन)",
    "शामिल हों ({coins} कॉइन)",
    ["coins"],
)
add("contestEnter", "Enter Contest", "प्रतियोगितामा सामेल हुनुहोस्", "प्रतियोगिता में शामिल हों")
add("leaderboardGlobal", "Global", "विश्व", "विश्व")
add("leaderboardFriends", "Friends", "साथी", "दोस्त")
add("leaderboardLeague", "League", "लिग", "लीग")
add("leaderboardDonors", "Donors", "दानकर्ता", "दानकर्ता")
add("leaderboardNoRank", "No rank yet — complete a quiz to enter the leaderboard.", "अहिलेसम्म कुनो अंक छैन — लिडरबोर्डमा पर्न एउटा क्विज़ पूरा गर्नुहोस्।", "अभी तक कोई रैंक नहीं — लीडरबोर्ड में आने के लिए एक क्विज़ पूरा करें।")
add("leaderboardMyRank", "MY RANK", "मेरो अंक", "मेरा रैंक")
add(
    "leaderboardRankIn",
    "#{rank} in {scope}",
    "{scope} मा #{rank}",
    "{scope} में #{rank}",
    ["rank", "scope"],
)
add(
    "leaderboardUnrankedIn",
    "Unranked in {scope}",
    "{scope} मा अंक छैन",
    "{scope} में अनरैंक",
    ["scope"],
)
add("leaderboardScore", "Score: {score}", "अंक: {score}", "अंक: {score}", ["score"])
add("leaderboardNoEntries", "No entries yet", "अहिलेसम्म कुनै प्रविष्टि छैन", "अभी तक कोई प्रविष्टि नहीं")
add("leaderboardBeFirst", "Be the first to claim the top spot!", "पहिलो स्थान ओगट्ने पहिलो बन्नुहोस्!", "पहला स्थान लेने वाले बनें!")
add(
    "leaderboardFriendsHint",
    "Add friends to compete — server segments friends automatically.",
    "प्रतिस्पर्धाका लागि साथी थप्नुहोस् — सर्भरले साथीहरू आफैँ छुट्याउँछ।",
    "प्रतिस्पर्धा के लिए दोस्त जोड़ें — सर्वर दोस्तों को अपने आप अलग करता है।",
)
add(
    "leaderboardLeagueHint",
    "League is seasonal — join via events/contests to qualify.",
    "लिग मौसमिक हो — योग्य हुन कार्यक्रम/प्रतियोगितामा सामेल हुनुहोस्।",
    "लीग मौसमी है — योग्य होने के लिए कार्यक्रम/प्रतियोगिता में शामिल हों।",
)
add("leaderboardNoEntriesShort", "No entries", "कुनै प्रविष्टि छैन", "कोई प्रविष्टि नहीं")
add("leaderboardCompeteToAppear", "Compete to appear here.", "यहाँ देखिन प्रतिस्पर्धा गर्नुहोस्।", "यहाँ दिखने के लिए प्रतिस्पर्धा करें।")
add("leaderboardNoDonors", "No donors yet", "अहिलेसम्म कुनै दानकर्ता छैन", "अभी तक कोई दानकर्ता नहीं")
add("leaderboardSupportToAppear", "Support the platform to appear here.", "यहाँ देखिन प्लेटफर्म सहयोग गर्नुहोस्।", "यहाँ दिखने के लिए प्लेटफ़ॉर्म का समर्थन करें।")
add(
    "leaderboardScoreAttempts",
    "Score {score} • {attempts} attempts",
    "अंक {score} • {attempts} प्रयास",
    "अंक {score} • {attempts} प्रयास",
    ["score", "attempts"],
)

# ── learning ────────────────────────────────────────────────────────────────
add("learningGoalLabel", "Goal #{number}", "लक्ष्य #{number}", "लक्ष्य #{number}", ["number"])
add("learningToday", "Today", "आज", "आज")
add(
    "learningGoalId",
    "Goal ID",
    "लक्ष्य ID",
    "लक्ष्य ID",
)
add(
    "learningTrackId",
    "Track ID",
    "ट्र्याक ID",
    "ट्रैक ID",
)
add("learningTargetDate", "Target date", "लक्ष्य मिति", "लक्ष्य तिथि")
add("learningDailyMinutes", "Daily minutes", "दैनिक मिनेट", "दैनिक मिनट")
add("learningIntensity", "Intensity", "तीव्रता", "तीव्रता")
add("learningPlacement", "Placement", "स्थान", "स्थान")
add(
    "learningMastery",
    "{percent}% mastery across {topics} topics (MasteryService::computeReadiness)",
    "{topics} विषयमा {percent}% दक्षता (MasteryService::computeReadiness)",
    "{topics} विषयों में {percent}% दक्षता (MasteryService::computeReadiness)",
    ["percent", "topics"],
)
add("learningReadinessValue", "Readiness: {value}", "तयारी: {value}", "तैयारी: {value}", ["value"])
add("learningDeleteGoalTitle", "Delete goal?", "लक्ष्य मेटाउने?", "लक्ष्य मिटाएं?")
add(
    "learningDeleteGoalBody",
    "This will permanently delete the goal. Daily plans remain but no new plans will be built.",
    "यसले लक्ष्य स्थायी रूपमा मेटाउँछ। दैनिक योजनाहरू रहन्छन् तर नयाँ योजना बनाइँदैन।",
    "यह लक्ष्य स्थायी रूप से मिटा देता है। दैनिक योजनाएं बनी रहती हैं पर नई योजनाएं नहीं बनेंगी।",
)
add("learningGoalDeleted", "Goal deleted", "लक्ष्य मेटाइयो", "लक्ष्य मिटा दिया गया")
add("learningDeleting", "Deleting…", "मेटाउँदै…", "मिटा रहे हैं…")
add("learningDeleteGoal", "Delete goal", "लक्ष्य मेटाउनुहोस्", "लक्ष्य मिटाएं")
add("learningOpenTodayPlan", "Open Today plan", "आजको योजना खोल्नुहोस्", "आज की योजना खोलें")
add("learningBackToTracks", "Back to tracks", "ट्र्याकमा फर्कनुहोस्", "ट्रैक पर लौटें")
add("learningTodaysPlan", "Today's Plan", "आजको योजना", "आज की योजना")
add("learningNoActiveGoal", "No active goal", "कुनै सक्रिय लक्ष्य छैन", "कोई सक्रिय लक्ष्य नहीं")
add(
    "learningNoActiveGoalBody",
    "Create a learning goal from Tracks to get a Today plan. If you already have one, it will show up here.",
    "आजको योजना पाउन ट्र्याकहरूबाट सिकाइको लक्ष्य बनाउनुहोस्। पहिले नै भए यहाँ देखिन्छ।",
    "आज की योजना पाने के लिए ट्रैक से सीखने का लक्ष्य बनाएं। पहले से है तो यहाँ दिखेगा।",
)
add("learningBrowseTracks", "Browse tracks", "ट्र्याकहरू हेर्नुहोस्", "ट्रैक ब्राउज़ करें")
add("learningPlanLabel", "Plan #{number}", "योजना #{number}", "योजना #{number}", ["number"])
add("learningPlanGoal", "{meta} • Goal #{number}", "{meta} • लक्ष्य #{number}", "{meta} • लक्ष्य #{number}", ["meta", "number"])
add(
    "learningCompletedCount",
    "{done}/{total} completed",
    "{done}/{total} पूरा",
    "{done}/{total} पूरे",
    ["done", "total"],
)
add("learningMinBudget", "{minutes} min budget", "{minutes} मिनेट बजट", "{minutes} मिनट बजट", ["minutes"])
add(
    "learningNoTasksBody",
    "Check back tomorrow — daily autopilot builds Review-first + new topics.",
    "भोलि हेर्नुहोस् — दैनिक स्वचालनले दोहोराइ-पहिले + नयाँ विषय बनाउँछ।",
    "कल देखें — दैनिक ऑटोपायलट समीक्षा-पहले + नए विषय बनाता है।",
)
add("learningMinutes", "{minutes} min", "{minutes} मिनेट", "{minutes} मिनट", ["minutes"])
add("learningItemCompleted", "Item completed", "काम पूरा भयो", "कार्य पूरा हुआ")
add("learningReviewsDue", "Reviews due", "दोहोराइ बाँकी", "दोहराव बाकी")
add("learningTitle", "Learning", "सिकाइ", "सीखना")
add("learningReviewsCountFailed", "Could not load your reviews due count", "तपाईंका दोहोराइको संख्या लोड गर्न सकिएन", "आपके दोहराव की संख्या लोड नहीं हो सकी")
add("learningTracks", "Tracks", "ट्र्याक", "ट्रैक")
add(
    "learningNoTracks",
    "No tracks yet — they are published by our team as they finish",
    "अहिलेसम्म कुनै ट्र्याक छैन — हाम्रो टोलीले तयार भएपछि प्रकाशित गर्छ",
    "अभी तक कोई ट्रैक नहीं — हमारी टीम तैयार होने पर प्रकाशित करती है",
)
add("learningAskAiTutor", "Ask AI Tutor", "AI ट्युटरलाई सोध्नुहोस्", "AI ट्यूटर से पूछें")
add(
    "learningStreamingNote",
    "Answers come back a little at a time rather than all at once, so you can start reading straight away.",
    "उत्तर एकैपटक होइन, बिस्तारै आउँछन्, त्यसैले तपाईं तुरुन्तै पढ्न सक्नुहुन्छ।",
    "उत्तर एक साथ नहीं, थोर-थोरकर आते हैं, इसलिए आप तुरंत पढ़ना शुरू कर सकते हैं।",
)
add("learningNoTasks", "No tasks — check back tomorrow", "कुनै काम छैन — भोलि हेर्नुहोस्", "कोई काम नहीं — कल देखें")
add(
    "learningReviewsDueSrs",
    "{count} reviews due (SRS)",
    "{count} दोहोराइ बाँकी (SRS)",
    "{count} दोहराव बाकी (SRS)",
    ["count"],
)
add("learningReviewAction", "Review", "दोहोराउनुहोस्", "दोहराएं")
add("learningGoalCreatedForTrack", "Goal created for track #{number}", "ट्र्याक #{number} का लागि लक्ष्य बनाइयो", "ट्रैक #{number} के लिए लक्ष्य बनाया गया", ["number"])
add("learningTracksTitle", "Learning Tracks", "सिकाइका ट्र्याक", "सीखने के ट्रैक")
add("learningTodayPlan", "Today plan", "आजको योजना", "आज की योजना")
add("learningNodesCount", "{count} nodes", "{count} नोड", "{count} नोड", ["count"])
add("learningGoalsCount", "{count} goals", "{count} लक्ष्य", "{count} लक्ष्य", ["count"])
add("learningCreating", "Creating…", "बनाउँदै…", "बना रहे हैं…")
add("learningCreateGoal", "Create goal", "लक्ष्य बनाउनुहोस्", "लक्ष्य बनाएं")
add("learningReviewsDueTitle", "Reviews Due", "दोहोराइ बाँकी", "दोहराव बाकी")
add(
    "learningAllCaughtUp",
    "You are all caught up! FSRS will schedule the next reviews after you master new atoms.",
    "तपाईं सबै पूरा गर्नुभयो! नयाँ कण सिकाएपछि FSRS ले अर्को दोहोराइ तोक्नेछ।",
    "आप सब पूरा कर चुके हैं! नए अणु सीखने के बाद FSRS अगली समीक्षा तय करेगा।",
)
add(
    "learningReviewMeta",
    "Review #{number} • atom {atom} • {state}",
    "दोहोराइ #{number} • कण {atom} • {state}",
    "दोहराव #{number} • अणु {atom} • {state}",
    ["number", "atom", "state"],
)
add("learningInterval", "I{index}", "I{index}", "I{index}", ["index"])
add("learningDueDate", "Due {date}", "{date} सम्म", "{date} तक", ["date"])
add("learningLapses", "{count} lapses", "{count} पटक छुटे", "{count} बार छूटे", ["count"])
add("learningGradeAgain", "Again", "फेरि", "फिर")
add("learningGradeHard", "Hard", "गाह्रो", "कठिन")
add("learningGradeGood", "Good", "राम्रो", "अच्छा")
add("learningGradeEasy", "Easy", "सजिलो", "आसान")
add(
    "learningGradingNote",
    "Grading is recorded safely, and your next review date is worked out for you. Double-tapping cannot lose your progress.",
    "अंक सुरक्षित रूपमा दर्ता हुन्छ अनि अर्को दोहोराइको मिति तपाईंका लागि निकालिन्छ। दुई पटक थिचे पनि प्रगति हराइँदैन।",
    "अंक सुरक्षित रूप से दर्ज होता है और अगली समीक्षा तिथि आपके लिए निकाली जाती है। दो बार दबाने से भी प्रगति नहीं जाती।",
)

# ── syllabus ────────────────────────────────────────────────────────────────
add("syllabusTitle", "Syllabus", "पाठ्यक्रम", "पाठ्यक्रम")
add(
    "syllabusNoNodes",
    "This syllabus has no published nodes yet.",
    "यो पाठ्यक्रममा अहिलेसम्म कुनै नोड प्रकाशित छैन।",
    "इस पाठ्यक्रम में अभी तक कोई नोड प्रकाशित नहीं है।",
)
add("syllabusExaminable", "examinable", "परीक्षामा", "परीक्षा में")
add("syllabusQuestions", "questions", "प्रश्न", "प्रश्न")
add("syllabusPaperBlueprint", "Paper blueprint", "प्रश्नपत्रको ढाँचा", "प्रश्नपत्र ढांचा")
add("syllabusPapersCount", "{count} papers", "{count} प्रश्नपत्र", "{count} प्रश्नपत्र", ["count"])
add(
    "syllabusMarksQuestions",
    "{marks} marks · {questions} questions",
    "{marks} अंक · {questions} प्रश्न",
    "{marks} अंक · {questions} प्रश्न",
    ["marks", "questions"],
)
add("syllabusNegativeMarking", "Negative marking: {mode}", "नकारात्मक अंक: {mode}", "नकारात्मक अंक: {mode}", ["mode"])
add("syllabusMarks", "{marks} marks", "{marks} अंक", "{marks} अंक", ["marks"])
add(
    "syllabusBlueprintMismatch",
    "The section marks do not add up to the paper total. Treat this blueprint as unverified.",
    "खण्डका अंकहरू प्रश्नपत्रको कुलसँग बराबर छैनन्। यो ढाँचलाई प्रमाणित नमुनेर लिनुहोस्।",
    "खंडों के अंक प्रश्नपत्र के कुल के बराबर नहीं हैं। इस ढांच को असत्यापित मानें।",
)
add("syllabusCoversTopics", "Covers {count} syllabus topics", "{count} पाठ्यक्रम विषय ओगट्छ", "{count} पाठ्यक्रम विषय कवर करता है", ["count"])
add("syllabusSearchTopics", "Search topics", "विषय खोज्नुहोस्", "विषय खोजें")
add("syllabusNoPublished", "No syllabus has been published yet.", "अहिलेसम्म कुनै पाठ्यक्रम प्रकाशित भएको छैन।", "अभी तक कोई पाठ्यक्रम प्रकाशित नहीं हुआ है।")
add("syllabusTopicsCount", "{count} topics", "{count} विषय", "{count} विषय", ["count"])
add("syllabusNotCurrent", "Not current", "हालकै होइन", "वर्तमान नहीं")

# ── books ───────────────────────────────────────────────────────────────────
add("booksTitle", "Books", "पुस्तकहरू", "किताबें")
add("booksSearch", "Search books", "पुस्तक खोज्नुहोस्", "किताबें खोजें")
add("booksNonePublished", "No books have been published yet.", "अहिलेसम्म कुनै पुस्तक प्रकाशित भएको छैन।", "अभी तक कोई किताब प्रकाशित नहीं हुई है।")
add("booksNoMatch", "No books match \"{query}\".", "\"{query}\" सँग मिल्ने कुनै पुस्तक छैन।", "\"{query}\" से मेल खाने कोई किताब नहीं।", ["query"])
add(
    "booksProgress",
    "{percent}% · page {page}",
    "{percent}% · पृष्ठ {page}",
    "{percent}% · पृष्ठ {page}",
    ["percent", "page"],
)
add("booksChapters", "Chapters", "अध्यायहरू", "अध्याय")
add("booksNoChapters", "No chapters published yet.", "अहिलेसम्म कुनै अध्याय प्रकाशित भएको छैन।", "अभी तक कोई अध्याय प्रकाशित नहीं हुआ।")
add("booksChapterTest", "Chapter test", "अध्यायको परीक्षा", "अध्याय का टेस्ट")
add("booksReadChapter", "Read the chapter", "अध्याय पढ्नुहोस्", "अध्याय पढ़ें")
add("booksTakeTest", "Take test ({count})", "परीक्षा दिनुहोस् ({count})", "टेस्ट दें ({count})", ["count"])
add("booksNoTopics", "This chapter has no topics to open yet.", "यो अध्यायमा अहिलेसम्म खोल्नुपर्ने कुनै विषय छैन।", "इस अध्याय में अभी तक खोलने को कोई विषय नहीं है।")

# ── downloads ───────────────────────────────────────────────────────────────
add("downloadsClearTitle", "Clear offline content?", "अफलाइन सामग्री मेटाउने?", "ऑफ़लाइन सामग्री मिटाएं?")
add(
    "downloadsClearBody",
    "This removes all cached questions. You can re-download anytime while online.",
    "यसले क्यास गरिएका सबै प्रश्न हटाउँछ। इन्टरनेट भएको बेला जुनसुकै बेला पुनः डाउनलोड गर्न सकिन्छ।",
    "यह कैश किए सभी प्रश्न हटा देता है। इंटरनेट होने पर आप कभी भी फिर से डाउनलोड कर सकते हैं।",
)
add("downloadsClear", "Clear", "हटाउनुहोस्", "हटाएं")
add("downloadsStorageUnreadable", "Could not read offline storage", "अफलाइन भण्डारण पढ्न सकिएन", "ऑफ़लाइन स्टोरेज नहीं पढ़ा जा सका")
add(
    "downloadsNothingReported",
    "Nothing is reported rather than showing a false zero.",
    "झुटो शून्य देखाउनेभन्दा केही पनि देखाइँदैन।",
    "झूठा जीरो दिखाने के बजाय कुछ भी नहीं दिखाया जाता।",
)
add("downloadsCachedQuestions", "{count} questions cached", "{count} प्रश्न क्यास भयो", "{count} प्रश्न कैश हैं", ["count"])
add(
    "downloadsCacheSize",
    "{subjects} subjects · ~{size} KB",
    "{subjects} विषय · ~{size} KB",
    "{subjects} विषय · ~{size} KB",
    ["subjects", "size"],
)
add("downloadsLastCached", "Last cached", "अन्तिम क्यास", "अंतिम कैश")
add("downloadsNever", "Never", "कहिल्यै होइन", "कभी नहीं")
add("downloadsDailyMidnight", "Daily at midnight (while app open)", "दैनिक मध्यरातमा (एप खुला हुँदा)", "दैनिक आधी रात को (ऐप खुला रहने पर)")
add("downloadsAutoDownload", "Auto-download", "स्वतः डाउनलोड", "स्वतः डाउनलोड")
add("downloadsPrefetchNow", "Prefetch daily pack now", "दैनिक प्याक अहिले नै ल्याउनुहोस्", "दैनिक पैक अभी प्रीफ़ेच करें")
add("downloadsClearAction", "Clear offline content", "अफलाइन सामग्री मेटाउनुहोस्", "ऑफ़लाइन सामग्री मिटाएं")

# ── rewards ─────────────────────────────────────────────────────────────────
add("rewardsSpinWheel", "Spin the wheel", "चक्र घुमाउनुहोस्", "चक्र घुमाएं")
add("rewardsCheckInUnavailable", "Check-in unavailable", "चेक-इन उपलब्ध छैन", "चेक-इन उपलब्ध नहीं")
add("rewardsDailyCheckIn", "Daily check-in", "दैनिक चेक-इन", "दैनिक चेक-इन")
add("rewardsDayStreak", "day {count}", "{count} दिन", "{count} दिन", ["count"])
add("rewardsToday", "today", "आज", "आज")
add("rewardsTomorrow", "tomorrow", "भोलि", "कल")
add("rewardsClaimedToday", "Claimed today", "आज दावी गरियो", "आज दावा किया गया")
add("rewardsCheckInFor", "Check in for {coins} coins", "{coins} क्विनका लागि चेक-इन गर्नुहोस्", "{coins} कॉइन के लिए चेक-इन करें", ["coins"])
add("rewardsSpinUnavailable", "Spin wheel unavailable", "चक्र उपलब्ध छैन", "चक्र उपलब्ध नहीं")
add("rewardsSpin", "Spin", "घुमाउनुहोस्", "घुमाएं")
add("rewardsComeBackLater", "Come back later", "पछि आउनुहोस्", "बाद में आएं")
add("rewardsNextSpin", "Next spin {date}", "अर्को पटक {date}", "अगली बार {date}", ["date"])
add("adsWatchToEarn", "Watch ad for coins", "क्विनका लागि विज्ञापन हेर्नुहोस्", "कॉइन के लिए विज्ञापन देखें")
add("adsRewardGranted", "Reward added to your wallet", "पुरस्कार वालेटमा थपियो", "पुरस्कार वॉलेट में जोड़ा गया")
add("adsRewardFailed", "Ad could not be verified. Try again.", "विज्ञापन प्रमाणित भएन। फेरि प्रयास गर्नुहोस्।", "विज्ञापन सत्यापित नहीं हो सका। फिर प्रयास करें।")
add("adsRewardUnavailable", "Ads are not available here", "यहाँ विज्ञापन उपलब्ध छैन", "यहाँ विज्ञापन उपलब्ध नहीं है")

# ── game ────────────────────────────────────────────────────────────────────
add("gameLevelLabel", "Level {number}", "तह {number}", "स्तर {number}", ["number"])
add("gameBossLevel", "Boss level", "बड तह", "बॉस स्तर")
add("gameChapterLevel", "Chapter level", "अध्याय तह", "अध्याय स्तर")
add("gameSecondsPerQuestion", "{seconds}s per question", "प्रति प्रश्न {seconds}s", "प्रति प्रश्न {seconds}s", ["seconds"])
add("gameBestScore", "Best score", "उत्कृष्ट अंक", "सर्वश्रेष्ठ अंक")
add("gameBestAccuracy", "Best accuracy", "उत्कृष्ट शुद्धता", "सर्वश्रेष्ठ शुद्धता")
add("gameBestTime", "Best time", "उत्कृष्ट समय", "सर्वश्रेष्ठ समय")
add("gameBestTimeSeconds", "{seconds}s", "{seconds} सेकेन्ड", "{seconds} सेकंड", ["seconds"])
add("gameStartLevel", "Start level", "तह सुरु गर्नुहोस्", "स्तर शुरू करें")
add("gameNotPlayable", "Not playable yet", "अहिले खेल्न मिल्दैन", "अभी खेलने योग्य नहीं")
add(
    "gameWorldNoCourse",
    "This world has no quiz course linked to it yet, so there is nothing to play. Ask an admin to set the world's course.",
    "यो वर्ल्डसँग अहिलेसम्म कुनै क्विज़ कोर्स जोडिएको छैन, त्यसैले खेल्नुपर्ने केही छैन। प्रशासकलाई वर्ल्डको कोर्स सेट गर्न भन्नुहोस्।",
    "इस वर्ल्ड से अभी तक कोई क्विज़ कोर्स नहीं जुड़ा है, इसलिए खेलने को कुछ नहीं है। एडमिन से वर्ल्ड का कोर्स सेट करवाएं।",
)
add("gameWorldsTitle", "Worlds", "वर्ल्डहरू", "वर्ल्ड")
add("gameWorldsLoadFailed", "Could not load worlds", "वर्ल्डहरू लोड गर्न सकिएन", "वर्ल्ड लोड नहीं हो सके")
add("gameNoWorlds", "No worlds yet", "अहिलेसम्म कुनै वर्ल्ड छैन", "अभी तक कोई वर्ल्ड नहीं")
add(
    "gameNoWorldsBody",
    "The server has not published any game worlds.",
    "सर्भरले अहिलेसम्म कुनै वर्ल्ड प्रकाशित गरेको छैन।",
    "सर्वर ने अभी तक कोई वर्ल्ड प्रकाशित नहीं किया है।",
)
add("gameNeedsSubscription", "Requires a subscription plan.", "सदस्यता योजना चाहिन्छ।", "सदस्यता योजना आवश्यक है।")
add("gameWorldNotFound", "World not found", "वर्ल्ड भेटिएन", "वर्ल्ड नहीं मिला")
add("gameStarsProgress", "{earned} / {total} stars", "{earned} / {total} स्टार", "{earned} / {total} सितारे", ["earned", "total"])
add("gameWorldMapFailed", "Could not load world map", "वर्ल्ड नक्सा लोड गर्न सकिएन", "वर्ल्ड मैप लोड नहीं हो सका")
add("gameMissionsTitle", "Missions", "मिसन", "मिशन")
add("gameMissionsFailed", "Could not load missions", "मिसनहरू लोड गर्न सकिएन", "मिशन लोड नहीं हो सके")
add("gameNoMissions", "No missions yet", "अहिलेसम्म कुनै मिसन छैन", "अभी तक कोई मिशन नहीं")
add("gameNoMissionsBody", "The server has not published any missions for you.", "सर्भरले तपाईंका लागि कुनै मिसन प्रकाशित गरेको छैन।", "सर्वर ने आपके लिए कोई मिशन प्रकाशित नहीं किया है।")
add("gameClaimAll", "Claim all", "सबै दावी गर्नुहोस्", "सभी दावा करें")
add("gameClaimCoins", "Claim {coins} coins", "{coins} क्विन दावी गर्नुहोस्", "{coins} कॉइन दावा करें", ["coins"])
add("gameClaimed", "Claimed", "दावी गरियो", "दावा किया")

# ── numericals ──────────────────────────────────────────────────────────────
add("numericalsTitle", "Numerical", "सङ्ख्यात्मक", "संख्यात्मक")
add("numericalsNew", "New numbers", "नयाँ सङ्ख्या", "नए अंक")
add("numericalsCheck", "Check answer", "उत्तर जाँच्नुहोस्", "उत्तर जांचें")
add("numericalsShowSolution", "Show worked solution", "चरणबद्ध समाधान हेर्नुहोस्", "चरणबद्ध हल देखें")
add("numericalsCorrect", "Correct{reason}", "सही{reason}", "सही{reason}", ["reason"])
add(
    "numericalsNotCorrect",
    "Not correct. Try again, or open the worked solution.",
    "गलत छ। फेरि प्रयास गर्नुहोस्, वा चरणबद्ध समाधान हेर्नुहोस्।",
    "गलत है। फिर से कोशिश करें, या चरणबद्ध हल देखें।",
)
add("numericalsFlagged", "The server has flagged this problem for review.", "सर्भरले यो प्रश्न पुनरावलोकनका लागि चिन्हित गरेको छ।", "सर्वर ने यह प्रश्न समीक्षा के लिए चिह्नित किया है।")
add("numericalsWorkedSolution", "Worked solution", "चरणबद्ध समाधान", "चरणबद्ध हल")
add("numericalsComputedBy", "Computed by: {source}", "गणना गर्ने: {source}", "गणना करने वाला: {source}", ["source"])
add(
    "numericalsFlaggedWarning",
    "Flagged by the server for review — treat this answer with care.",
    "सर्भरले पुनरावलोकनका लागि चिन्हित गरेको छ — यो उत्तर सावधानीले हेर्नुहोस्।",
    "सर्वर ने समीक्षा के लिए चिह्नित किया है — इस उत्तर को सावधानी से देखें।",
)
add("numericalsOpenInCalculator", "Open in calculator", "क्यालकुलेटरमा खोल्नुहोस्", "कैलकुलेटर में खोलें")

# ── store ───────────────────────────────────────────────────────────────────
add("storeEquipped", "Equipped!", "लगाइयो!", "लगा लिया गया!")
add("storeEquipFailed", "Could not equip that item.", "त्यो वस्तु लगाउन सकिएन।", "वह आइटम लगा नहीं सका।")
add("storeWardrobeTitle", "Wardrobe", "वार्डरोब", "वॉर्डरोब")
add("storeEquippedLabel", "Equipped", "लगाइएको", "लगाया गया")
add("storeNothingEquipped", "Nothing equipped", "केही पनि लगाइएको छैन", "कुछ भी लगाया नहीं है")
add(
    "storeNothingEquippedBody",
    "Buy assets in the Premium Store, then equip them here.",
    "प्रिमियम स्टोरबाट एसेट किन्नुहोस्, अनि यहाँ लगाउनुहोस्।",
    "प्रीमियम स्टोर से एसेट खरीदें, फिर यहाँ लगाएं।",
)
add("storeAvailableToEquip", "Available to equip", "लगाउन मिल्ने", "लगाने योग्य")
add(
    "storeEquipHint",
    "Tap Equip to try it on. If you tap twice you are never equipped twice.",
    "लगाउन थिच्नुहोस्। दुई पटक थिचे पनि दुई पटक लगाइँदैन।",
    "लगाने के लिए दबाएं। दो बार दबाने पर भी दो बार लगता नहीं।",
)
add("storeNoAssets", "No assets yet — visit Premium Store.", "अहिलेसम्म कुनै एसेट छैन — प्रिमियम स्टोर हेर्नुहोस्।", "अभी तक कोई एसेट नहीं — प्रीमियम स्टोर देखें।")
add("storeClearSlot", "Clear {slot}", "{slot} हटाउनुहोस्", "{slot} हटाएं", ["slot"])
add("storeTitle", "Premium Store", "प्रिमियम स्टोर", "प्रीमियम स्टोर")
add("storeAll", "All", "सबै", "सभी")
add("storeAssetsCount", "{count} assets", "{count} एसेट", "{count} एसेट", ["count"])
add("storeNoAssetsInCategory", "No assets in this category.", "यस श्रेणीमा कुनै एसेट छैन।", "इस श्रेणी में कोई एसेट नहीं है।")
add("storeTrading", "Trading", "व्यापार", "व्यापार")
add(
    "storeTradingExplain",
    "Buy resources and bundles with coins, or sell what you no longer need.",
    "क्विनबाट स्रोत र बन्डल किन्नुहोस्, वा अब चाहिएको वस्तु बेच्नुहोस्।",
    "कॉइन से संसाधन और बंडल खरीदें, या अब ज़रूरी नहीं वस्तु बेचें।",
)
add("storeCoinShop", "Coin shop", "क्विन शप", "कॉइन शॉप")
add("storeSellItems", "Sell items", "वस्तु बेच्नुहोस्", "आइटम बेचें")
add("storeOwnedBadge", "OWNED", "आफूले भएको", "आपके पास")
add("storeOwned", "Owned", "आफ्नो", "आपका")
add("storeEmptyEquip", "Empty - equip from store", "खाली — स्टोरबाट लगाउनुहोस्", "खाली — स्टोर से लगाएं")

# ── EICE ────────────────────────────────────────────────────────────────────
add("eiceTitle", "Exam Intelligence", "परीक्षा बुद्धि", "परीक्षा बुद्धि")
add(
    "eiceExplain",
    "Everything here is worked out on our servers from your real answer history, so nothing is shown unless it is true.",
    "यहाँ भएको सबै कुरा तपाईंको वास्तविक उत्तर इतिहासबाट हाम्रो सर्भरमा निकालिन्छ, त्यसैले सत्य नभएसम्म केही देखाइँदैन।",
    "यहाँ की हर चीज़ आपके असली उत्तर इतिहास से हमारे सर्वर पर निकाली जाती है, इसलिए सच न हो तो कुछ नहीं दिखाया जाता।",
)
add("eiceCoach", "Coach — your plan", "कोच — तपाईंको योजना", "कोच — आपकी योजना")
add("eiceSprint", "Sprint — 7-day recall queue", "स्प्रिन्ट — ७ दिनेको दोहोराइ क्यु", "स्प्रिंट — 7-दिन की समीक्षा कतार")
add("eiceWeeklyReport", "Weekly report", "साप्ताहिक प्रतिवेदन", "साप्ताहिक रिपोर्ट")
add("eiceTriage", "Triage — cover or skip", "त्रायज — ओगट्ने वा छाड्ने", "ट्रायेज — कवर करें या छोड़ें")
add("eiceStudyPlan", "Study plan — day by day", "अध्ययन योजना — दिन अनुसार", "अध्ययन योजना — दिन अनुसार")
add("eiceStudyPlanCombined", "All courses — study plan", "सबै पाठ्यक्रम — अध्ययन योजना", "सभी पाठ्यक्रम — अध्ययन योजना")
add("eiceExamIn", "Exam in {time}", "परीक्षा {time} पछि", "परीक्षा {time} बाद", ["time"])
add(
    "eiceCountdownParts",
    "{days}d {hours}h {minutes}m {seconds}s",
    "{days} दिन {hours} घण्टा {minutes} मिनेट {seconds} सेकेन्ड",
    "{days} दिन {hours} घंटे {minutes} मिनट {seconds} सेकंड",
    ["days", "hours", "minutes", "seconds"],
)

# ── battle ──────────────────────────────────────────────────────────────────
add("battleArena", "Battle Arena", "ब्याटल रिङ", "बैटल अरेना")
add("battleNoActiveMatch", "No active match", "कुनै सक्रिय म्याच छैन", "कोई सक्रिय मैच नहीं")
add("battleFindMatch", "Find a Match", "म्याच खोज्नुहोस्", "मैच खोजें")
add("battleNoQuestions", "This match has no questions", "यो म्याचमा कुनै प्रश्न छैन", "इस मैच में कोई प्रश्न नहीं है")
add("battleQuestionCounter", "Battle · Q{current}/{total}", "ब्याटल · प्रश्न{current}/{total}", "बैटल · प्रश्न{current}/{total}", ["current", "total"])
add("battleOpponentAnswered", "Opponent answered!", "प्रतिद्वन्द्वीले उत्तर दियो!", "विपक्षी ने उत्तर दिया!")
add("battleResultTitle", "Battle Result", "ब्याटल नतिजा", "बैटल परिणाम")
add("battleNoMatchToDisplay", "No match to display", "देखाउनुपर्ने कुनै म्याच छैन", "दिखाने कोई मैच नहीं")
add("battleVs", "VS", "विरुद्ध", "बनाम")
add("battleRematch", "Rematch", "पुनः भिडन्त", "रीमैच")
add("battleYou", "You", "तपाईं", "आप")
# The pure-domain BattleMatch defaults are deliberately empty: the label a
# reader sees for the local/remote player is chosen at render time from these
# two keys, so it follows the selected locale rather than the domain layer.
add("battleOpponent", "Opponent", "प्रतिद्वन्द्वी", "प्रतिदंद्वी")
add("battleResultWin", "YOU WIN!", "तपाईं जित्नुभयो!", "आप जीत गए!")
add("battleResultLoss", "Good Fight!", "राम्रो खेल!", "शानदार खेल!")
add("battleResultDraw", "DRAW", "बराबरी", "बराबरी")
add("battleResultPending", "Result pending", "नतिजा पर्खाइमा", "परिणाम लंबित")
add("battleChooseMode", "Choose a battle mode", "ब्याटल मोड छान्नुहोस्", "बैटल मोड चुनें")
add("battleMode1v1", "1 vs 1", "१ विरुद्ध १", "1 बनाम 1")
add("battleMode2v2", "2 vs 2", "२ विरुद्ध २", "2 बनाम 2")
add("battleMode3v3", "3 vs 3", "३ विरुद्ध ३", "3 बनाम 3")
add("battleMode5v5", "5 vs 5", "५ विरुद्ध ५", "5 बनाम 5")
add("battleTeamLabel", "Team {team}", "टोली {team}", "टीम {team}", ["team"])
add("battleTeamAlpha", "Team Alpha", "अल्फा टोली", "अल्फा टीम")
add("battleTeamBravo", "Team Bravo", "ब्रेभो टोली", "ब्रेवो टीम")
add("battlePlayers", "Players", "खेलाडी", "खिलाड़ी")
add(
    "battleConnectionFailed",
    "Could not connect to the live battle. Check your connection and try again.",
    "प्रत्यक्ष ब्याटलमा जोडिन सकिएन। जडान जाँचेर फेरि प्रयास गर्नुहोस्।",
    "लाइव बैटल से कनेक्ट नहीं हो सका। कनेक्शन देखें और फिर से प्रयास करें।",
)

# ── misc ────────────────────────────────────────────────────────────────────
add("liveEventsTitle", "Live Events", "प्रत्यक्ष कार्यक्रम", "लाइव कार्यक्रम")
add("liveEventsNone", "No live events", "कुनै प्रत्यक्ष कार्यक्रम छैन", "कोई लाइव कार्यक्रम नहीं")
add(
    "liveEventsNoneBody",
    "Scheduled and live events will appear here.",
    "तोकिएका र प्रत्यक्ष कार्यक्रमहरू यहाँ देखिन्छन्।",
    "निर्धारित और लाइव कार्यक्रम यहाँ दिखेंगे।",
)
add("notificationsTitle", "Notifications", "सूचनाहरू", "सूचनाएं")
add("notificationsMarkAllRead", "Mark all read", "सबै पढियो भनी जनाउनुहोस्", "सभी पढ़े हुए चिह्नित करें")
add("notificationsNone", "No notifications", "कुनै सूचना छैन", "कोई सूचना नहीं")
add("notificationsNoneBody", "Nothing new right now.", "अहिले नयाँ केही छैन।", "अभी कुछ नया नहीं है।")
add("notificationsLoadFailed", "Could not load notifications", "सूचनाहरू लोड गर्न सकिएन", "सूचनाएं लोड नहीं हो सकीं")
add("notificationsMarkFailed", "Could not mark that as read. Try again.", "त्यसलाई पढियो जनाउन सकिएन। फेरि प्रयास गर्नुहोस्।", "उसे पढ़ा हुआ चिह्नित नहीं कर सके। फिर से कोशिश करें।")
add("notificationsMarkAllFailed", "Could not mark everything as read.", "सबैलाई पढियो जनाउन सकिएन।", "सब कुछ पढ़ा हुआ चिह्नित नहीं कर सका।")
add("coursesLoadFailed", "Could not load courses. Check connection.", "कोर्सहरू लोड गर्न सकिएन। जडान जाँच्नुहोस्।", "कोर्स लोड नहीं हो सके। कनेक्शन जांचें।")
add("coursesNone", "No courses available", "कुनै कोर्स उपलब्ध छैन", "कोई कोर्स उपलब्ध नहीं")
add(
    "coursesNoneBody",
    "Civil engineering syllabi will appear here once published.",
    "सिभिल इन्जिनियरिङका पाठ्यक्रम प्रकाशित भएपछि यहाँ देखिन्छन्।",
    "सिविल इंजीनियरिंग के पाठ्यक्रम प्रकाशित होने पर यहाँ दिखेंगे।",
)
add("coursesTracksCount", "{count} syllabus tracks", "{count} पाठ्यक्रम ट्र्याक", "{count} पाठ्यक्रम ट्रैक", ["count"])
add("coursesBrowseQuestions", "Browse questions", "प्रश्नहरू हेर्नुहोस्", "प्रश्न ब्राउज़ करें")
add("coursesWhatYouGet", "Every course is a real question bank — no enrollment needed, open one and play. Answers are graded by the server.", "हरेक कोर्स वास्तविक प्रश्न बैंक हो — नाम नराखीकनै खोल्नुहोस् र खेल्नुहोस्। उत्तरहरू सर्भरले ग्रेड गर्छ।", "हर कोर्स एक असली प्रश्न बैंक है — नाम दिए बिना खोलें और खेलें। उत्तर सर्वर ग्रेड करता है।")
add("coursesSearchHint", "Search courses…", "कोर्स खोज्नुहोस्…", "कोर्स खोजें…")
add("coursesNoneFound", "No courses match \"{query}\"", "\"{query}\" सँग मिल्ने कुनै कोर्स छैन", "\"{query}\" से मिलने वाला कोई कोर्स नहीं", ["query"])
add("pageOf", "Page {current} of {total}", "पृष्ठ {current}/{total}", "पेज {current}/{total}", ["current", "total"])
add("previousPage", "Previous", "अघिल्लो", "पिछला")
add("nextPage", "Next", "अर्को", "अगला")
add("quizModesHelp", "How the modes work", "मोडहरू कसरी चल्छन्", "मोड कैसे चलते हैं")
add("modesWorldsBody", "A level journey — chapters, stars and bosses. Timed and server-graded; it counts for XP and ranking.", "स्तर यात्रा — अध्याय, तारा र बोस। समय सीमित, सर्भर-ग्रेडेड; XP र र्‍याङ्किङमा गनिन्छ।", "लेवल यात्रा — चैप्टर, स्टार और बॉस। समय-सीमित, सर्वर-ग्रेडेड; XP और रैंकिंग में गिनती है।")
add("modesPracticeBody", "Untimed drills from your bookmarks and weak topics. Server-graded, but no XP and no rank effect.", "बुकमार्क र कमजोर विषयबाट समय सीमा बिनाको अभ्यास। सर्भर-ग्रेडेड, तर XP वा र्‍याङ्किङ असर छैन।", "बुकमार्क और कमज़ोर विषयों से बिना समय-सीमा अभ्यास। सर्वर-ग्रेडेड, लेकिन XP या रैंकिंग असर नहीं।")
add("modesDailyBody", "One fresh set every day — bonus XP for keeping your streak alive.", "हरेक दिन एक नयाँ सेट — स्ट्रिक जोगाउन बोनस XP।", "हर दिन एक नया सेट — स्ट्रीक बनाए रखने के लिए बोनस XP।")
add("modesBattleBody", "A 1v1 duel against another player — same questions, faster correct answers win.", "अर्को खेलाडीसँग 1v1 भिडन्त — उही प्रश्न, छिटो सही उत्तर जित्छ।", "दूसरे खिलाड़ी से 1v1 मुकाबला — वही सवाल, तेज़ सही जवाब जीतता है।")
add("modesArcadeBody", "Timed runs — Survival, Lightning and True/False — every round scored by the server.", "समयबद्ध रन — सर्वाइभल, लाइटनिङ र सही/गलत — हर राउन्ड सर्भरले स्कोर गर्छ।", "समयबद्ध रन — सर्वाइवल, लाइटनिंग और सही/गलत — हर राउंड सर्वर स्कोर करता है।")
add("modesArcadeTitle", "Arcade Games", "आर्केड खेलहरू", "आर्केड गेम्स")
add("modesGotIt", "Got it", "बुझें", "समझ गया")
add("pscTitle", "PSC / Loksewa", "PSC / लोकसेवा", "PSC / लोकसेवा")
add(
    "pscBlueprintsFailed",
    "Could not load the PSC blueprints.\n{reason}",
    "PSC का ढाँचा लोड गर्न सकिएन।\n{reason}",
    "PSC के ब्लूप्रिन्ट लोड नहीं हो सके।\n{reason}",
    ["reason"],
)
add(
    "pscNoBlueprints",
    "No blueprints are published yet. Pull down to retry.",
    "अहिलेसम्म कुनै ढाँचा प्रकाशित छैन। तान्नुहोस् र फेरि प्रयास गर्नुहोस्।",
    "अभी तक कोई ब्लूप्रिन्ट प्रकाशित नहीं। नीचे खींचकर फिर से कोशिश करें।",
)
add("pscBlueprintMeta", "id: {id} • {questions} Qs", "id: {id} • {questions} प्रश्न", "id: {id} • {questions} प्रश्न", ["id", "questions"])
add("pscStartFailed", "Start exam failed (offline or 404)", "परीक्षा सुरु असफल (अफलाइन वा 404)", "परीक्षा शुरू विफल (ऑफ़लाइन या 404)")
add("pscStarted", "Exam started: {id}", "परीक्षा सुरु भयो: {id}", "परीक्षा शुरू हुई: {id}", ["id"])
add("achievementsBadges", "Badges", "ब्याज", "बैज")
add(
    "achievementsFailed",
    "Could not load achievements: {reason}",
    "उपलब्धि लोड गर्न सकिएन: {reason}",
    "उपलब्धियां लोड नहीं हो सकीं: {reason}",
    ["reason"],
)
add("achievementsNone", "No achievements yet — start quizzing!", "अहिलेसम्म कुनै उपलब्धि छैन — क्विज़ खेल्न सुरु गर्नुहोस्!", "अभी तक कोई उपलब्धि नहीं — क्विज़ खेलना शुरू करें!")
add("searchTitle", "Search", "खोज", "खोज")
add("searchHint", "Search questions, calculators, courses…", "प्रश्न, क्यालकुलेटर, कोर्स खोज्नुहोस्…", "प्रश्न, कैलकुलेटर, कोर्स खोजें…")
add("searchTry", "Try: levelling, RCC, Bernoulli", "जस्तै: levelling, RCC, Bernoulli", "जैसे: levelling, RCC, Bernoulli")
add("searchNoResults", "No results", "कुनै नतिजा छैन", "कोई परिणाम नहीं")
add("searchFailed", "Search failed: {reason}", "खोज असफल: {reason}", "खोज विफल: {reason}", ["reason"])
add("xpLevelLabel", "LVL {level}", "तह {level}", "स्तर {level}", ["level"])
add("xpProgress", "{current} / {total} XP", "{current} / {total} XP", "{current} / {total} XP", ["current", "total"])
add("xpTotal", "{amount} XP", "{amount} XP", "{amount} XP", ["amount"])
add("xpToNext", "{amount} to next", "अर्को तहसम्म {amount}", "अगले स्तर तक {amount}", ["amount"])
add("xpDayStreak", "{count} day streak", "{count} दिनको स्ट्रिक", "{count} दिन की स्ट्रीक", ["count"])
add("lottieOverlay", "lottie-overlay", "lottie-overlay", "lottie-overlay")
add("lottieTapToDismiss", "Tap to dismiss", "हटाउन थिच्नुहोस्", "हटाने के लिए दबाएं")
add(
    "lifelineCost",
    "{name} lifeline, {coins} coins",
    "{name} लाइफलाइन, {coins} क्विन",
    "{name} लाइफ़लाइन, {coins} कॉइन",
    ["name", "coins"],
)
add(
    "lifelineUnavailable",
    "{name} lifeline unavailable: {reason}",
    "{name} लाइफलाइन उपलब्ध छैन: {reason}",
    "{name} लाइफ़लाइन उपलब्ध नहीं: {reason}",
    ["name", "reason"],
)
add(
    "offlineCannotReach",
    "Can't reach our servers — progress syncs when the connection is back",
    "हाम्रो सर्भरसम्म पुग्न सकिएन — जडान फर्केपछि प्रगति सिंक हुन्छ",
    "हमारे सर्वर तक नहीं पहुँच सके — कनेक्शन लौटने पर प्रगति सिंक होगी",
)
add(
    "offlineBackOnline",
    "Back online — syncing your queued activity",
    "इन्टरनेट फर्कियो — तपाईंको कतारको गतिविधि सिंक हुँदैछ",
    "इंटरनेट वापस आ गया — आपकी कतार की गतिविधि सिंक हो रही है",
)
add("learningNoResponse", "No response (tutor offline).", "कुनै जवाफ छैन (ट्युटर अफलाइन)।", "कोई उत्तर नहीं (ट्यूटर ऑफ़लाइन)।")
add("socialApplyFailed", "Could not apply that code", "त्यो कोड लागू गर्न सकिएन", "वह कोड लागू नहीं कर सका")
add("responseCached", "OK (cached)", "ठीक छ (क्यास)", "ठीक है (कैश)")

# ── the last of tier 4 ──────────────────────────────────────────────────────
add(
    "battleTimer",
    "{seconds}s · {current}/{total}",
    "{seconds}s · {current}/{total}",
    "{seconds}s · {current}/{total}",
    ["seconds", "current", "total"],
)
add("battleShareUnavailable", "Share unavailable", "साझेदारी उपलब्ध छैन", "साझा करना उपलब्ध नहीं")
add("bookPageLabel", "Page {number}", "पृष्ठ {number}", "पृष्ठ {number}", ["number"])
add("bookMyHighlights", "My highlights", "मेरा हाइलाइट", "मेरे हाइलाइट")
add(
    "bookNoExtractableText",
    "This page has no extractable text. It may be an image-only scan.",
    "यो पृष्ठमा निकाल्न मिल्ने पाठ छैन। यो तस्बिर मात्र भएको स्क्यान हुन सक्छ।",
    "इस पृष्ठ में निकालने योग्य टेक्स्ट नहीं है। यह केवल छवि वाला स्कैन हो सकता है।",
)
add("bookPreviousPage", "Previous page", "अघिल्लो पृष्ठ", "पिछला पृष्ठ")
add("bookNextPage", "Next page", "अर्को पृष्ठ", "अगला पृष्ठ")
add("bookYourHighlights", "Your highlights", "तपाईंका हाइलाइट", "आपके हाइलाइट")
add("bookNoHighlights", "You have not highlighted anything yet.", "तपाईंले अझै केही हाइलाइट गर्नुभएको छैन।", "आपने अभी तक कुछ हाइलाइट नहीं किया है।")
add("bookImageNotText", "Image or diagram (not available as text)", "तस्बिर वा रेखाचित्र (पाठको रूपमा उपलब्ध छैन)", "छवि या आरेख (टेक्स्ट के रूप में उपलब्ध नहीं)")
add(
    "bookValueNotText",
    "{value} (not available as text)",
    "{value} (पाठको रूपमा उपलब्ध छैन)",
    "{value} (टेक्स्ट के रूप में उपलब्ध नहीं)",
    ["value"],
)
add("contestsNone", "No contests yet", "अहिलेसम्म कुनै प्रतियोगिता छैन", "अभी तक कोई प्रतियोगिता नहीं")
add(
    "contestsNoneBody",
    "Active and upcoming contests will appear here.",
    "सक्रिय र आउने प्रतियोगिताहरू यहाँ देखिन्छन्।",
    "सक्रिय और आने वाली प्रतियोगिताएं यहाँ दिखेंगी।",
)
add("eiceNoData", "No data available yet.", "अहिलेसम्म कुनै डाटा उपलब्ध छैन।", "अभी तक कोई डेटा उपलब्ध नहीं है।")
add("eiceNoDetails", "No details available yet.", "अहिलेसम्म कुनै विवरण उपलब्ध छैन।", "अभी तक कोई विवरण उपलब्ध नहीं है।")
add("eiceNothingHere", "Nothing here yet.", "यहाँ अहिलेसम्म केही छैन।", "यहाँ अभी तक कुछ नहीं है।")
add("eiceAndMore", "and {count} more…", "र {count} थप…", "और {count}…", ["count"])
add(
    "gameNoRewardData",
    "The server sent no reward data for this level yet.",
    "सर्भरले यो तहका लागि अझै पुरस्कारको डाटा पठायो छैन।",
    "सर्वर ने अभी तक इस स्तर के लिए इनाम डेटा नहीं भेजा है।",
)
add("gameMissionsReady", "{count} missions ready to claim", "{count} मिसन दावी गर्न तयार", "{count} मिशन दावा करने के लिए तैयार", ["count"])
add("gameRewardsWaiting", "{count} rewards waiting", "{count} पुरस्कार बाँकी", "{count} इनाम बाकी", ["count"])
add("leaderboardFriendsTitle", "Friends leaderboard", "साथीको लिडरबोर्ड", "दोस्तों का लीडरबोर्ड")
add("leaderboardLeagueTitle", "League leaderboard", "लिगको लिडरबोर्ड", "लीग का लीडरबोर्ड")
add("leaderboardMonthsShort", "{months}m", "{months} म.", "{months} म.", ["months"])
add("learningNoTracksTitle", "No tracks yet", "अहिलेसम्म कुनै ट्र्याक छैन", "अभी तक कोई ट्रैक नहीं")
add(
    "learningTracksBody",
    "Tracks will appear here as they are published. Check back soon.",
    "ट्र्याकहरू प्रकाशित भएपछि यहाँ देखिन्छन्। छिट्टै फेरि जाँच्नुहोस्।",
    "ट्रैक प्रकाशित होने पर यहाँ दिखेंगे। जल्द ही फिर देखें।",
)
add(
    "learningGradedNextDue",
    "Graded as {grade} — next due {date}",
    "{grade} भएर अंकित — अर्को {date} सम्म",
    "{grade} के रूप में अंकित — अगली बार {date} तक",
    ["grade", "date"],
)
add("learningNoReviewsDue", "No reviews due", "कुनै दोहोराइ बाँकी छैन", "कोई दोहराव बाकी नहीं")
add("liveEventsActive", "{count}{capacity} active", "{count}{capacity} सक्रिय", "{count}{capacity} सक्रिय", ["count", "capacity"])
add("liveEventsQuestions", "{count} Qs", "{count} प्रश्न", "{count} प्रश्न", ["count"])
add("liveEventsSecondsPerQuestion", "{seconds}s / Q", "{seconds}s / प्रश्न", "{seconds}s / प्रश्न", ["seconds"])
add("liveEventsJoined", "{count}{capacity} joined", "{count}{capacity} सामेल", "{count}{capacity} शामिल", ["count", "capacity"])
add(
    "numericalsAnswer",
    "Answer: {value}{unit}",
    "उत्तर: {value}{unit}",
    "उत्तर: {value}{unit}",
    ["value", "unit"],
)
add(
    "storeAssetMeta",
    "{rarity} • {slot} • {coins} coins",
    "{rarity} • {slot} • {coins} क्विन",
    "{rarity} • {slot} • {coins} कॉइन",
    ["rarity", "slot", "coins"],
)
add(
    "syllabusNoTopicMatch",
    "No topic matches \"{query}\".",
    "\"{query}\" सँग मिल्ने कुनै विषय छैन।",
    "\"{query}\" से मेल खाने कोई विषय नहीं।",
    ["query"],
)
add("syllabusExaminableCount", "{count} examinable", "{count} परीक्षामा", "{count} परीक्षा में", ["count"])

# ── the error catalogue ─────────────────────────────────────────────────────
# Every one of these reaches the user when something fails, and they are the
# most-read strings in the app after the navigation.
add("errSessionExpired", "Your session has expired. Please sign in again.", "तपाईंको सत्रको म्याद सकियो। कृपया फेरि साइन इन गर्नुहोस्।", "आपका सत्र समाप्त हो गया। कृपया फिर से साइन इन करें।")
add("errForbidden", "You do not have access to this resource.", "तपाईंलाई यो स्रोतमा पहुँच छैन।", "आपके पास इस संसाधन तक पहुँच नहीं है।")
add("errNotFound", "Not found.", "फेला परेन।", "नहीं मिला।")
add("errValidationRejected", "Some of the submitted values were rejected.", "पेश गरिएका केही मानहरू अस्वीकार भए।", "प्रस्तुत किए गए कुछ मान अस्वीकार कर दिए गए।")
add("errUpgradeRequired", "A newer version of the app is required.", "एपको नयाँ संस्करण चाहिन्छ।", "ऐप के नए संस्करण की आवश्यकता है।")
add("errRateLimited", "Too many requests. Please try again shortly.", "धेरै अनुरोध भए। कृपया छोटो समयमा फेरि प्रयास गर्नुहोस्।", "बहुत अधिक अनुरोध। कृपया थोड़ी देर में फिर से कोशिश करें।")
add("errServerTrouble", "The server is having trouble. Please try again.", "सर्भरमा समस्या छ। कृपया फेरि प्रयास गर्नुहोस्।", "सर्वर में समस्या है। कृपया फिर से कोशिश करें।")
add("errRequestFailedStatus", "Request failed with status {status}.", "अनुरोध {status} स्थितिमा असफल भयो।", "अनुरोध {status} स्थिति में विफल रहा।", ["status"])
add("errTimeout", "The request timed out. Check your connection and try again.", "अनुरोधको समय सकियो। जडान जाँचेर फेरि प्रयास गर्नुहोस्।", "अनुरोध का समय समाप्त हो गया। कनेक्शन जांचें और फिर से कोशिश करें।")
add("errUnreachable", "Could not reach the server. Check your connection and try again.", "सर्भरसम्म पुग्न सकिएन। जडान जाँचेर फेरि प्रयास गर्नुहोस्।", "सर्वर तक नहीं पहुँच सके। कनेक्शन जांचें और फिर से कोशिश करें।")
add("errCancelled", "The request was cancelled.", "अनुरोध रद्द गरियो।", "अनुरोध रद्द कर दिया गया।")
add("errBadCertificate", "The server certificate could not be verified.", "सर्भरको प्रमाणपत्र प्रमाणित गर्न सकिएन।", "सर्वर का प्रमाणपत्र सत्यापित नहीं हो सका।")
add("errTransformTimeout", "The server took too long to deliver the response.", "सर्भरले उत्तर दिन धेरै समय लियो।", "सर्वर को जवाब देने में बहुत समय लगा।")
add("errContractDrift", "The server sent a response this app does not understand. Please try again.", "सर्भरले यो एपले बुझ्न नसक्ने जवाफ पठायो। कृपया फेरि प्रयास गर्नुहोस्।", "सर्वर ने ऐसा जवाब भेजा जिसे यह ऐप नहीं समझ पाई। कृपया फिर से कोशिश करें।")

# ── error-code fallbacks — shown only when the server's error body carries no
#    message (the server's own localized copy always wins when present) ──────
add("errRequestFailed", "The request could not be completed.", "अनुरोध पूरा हुन सकेन।", "अनुरोध पूरा नहीं हो सका।")
add("errAuthInvalidCredentials", "Email or password is incorrect.", "इमेल वा पासवर्ड गलत छ।", "ईमेल या पासवर्ड गलत है।")
add("errAuthEmailUnverified", "Verify your email address to continue.", "जारी राख्न आफ्नो इमेल प्रमाणित गर्नुहोस्।", "जारी रखने के लिए अपना ईमेल सत्यापित करें।")
add("errAuthAccountDisabled", "This account has been disabled.", "यो खाता निष्क्रिय गरिएको छ।", "यह खाता निष्क्रिय कर दिया गया है।")
add("errAuthSocialFailed", "Sign-in with the provider failed. Try again.", "प्रदायकसँग साइन-इन असफल भयो। फेरि प्रयास गर्नुहोस्।", "प्रोवाइडर से साइन-इन विफल हुआ। फिर से कोशिश करें।")
add("errInsufficientCoins", "Not enough coins.", "पर्याप्त क्विन छैन।", "पर्याप्त कॉइन नहीं।")
add("errPlanUpgradeRequired", "Upgrade your plan to use this.", "यो प्रयोग गर्न आफ्नो प्लान अपग्रेड गर्नुहोस्।", "इसे उपयोग करने के लिए अपना प्लान अपग्रेड करें।")
add("errFeatureDisabled", "This feature is currently unavailable.", "यो सुविधा अहिले उपलब्ध छैन।", "यह सुविधा अभी उपलब्ध नहीं है।")
add("errIdempotencyConflict", "That action is already being processed.", "त्यो कार्य पहिले नै प्रक्रियामा छ।", "वह क्रिया पहले से प्रोसेस हो रही है।")
add("errMaintenance", "The app is under maintenance. Please try again soon.", "एप मर्मतमा छ। कृपया छिट्टै फेरि प्रयास गर्नुहोस्।", "ऐप रखरखाव में है। कृपया जल्द ही फिर से कोशिश करें।")

# ── streak self-service refusals (server reason slugs → copy) ───────────────
add("streakRepairNoMissedDay", "You have not missed a day — nothing to repair.", "तपाईंले दिन छुटाउनुभएको छैन — मर्मत गर्न केही छैन।", "आपने कोई दिन नहीं छोड़ा — मरम्मत करने के लिए कुछ नहीं।")
add("streakRepairWindowClosed", "The repair window for a missed day has closed.", "छुटेको दिनको मर्मत अवधि सकियो।", "छोड़े गए दिन की मरम्मत अवधि समाप्त हो गई।")
add("streakRepairMonthLimit", "You have used all repairs allowed this month.", "तपाईंले यो महिनाका सबै मर्मत प्रयोग गरिसक्नुभयो।", "आपने इस महीने की सारी मरम्मतें उपयोग कर ली हैं।")
add("streakRepairNoCoins", "Not enough coins — a repair costs 50.", "क्विन पर्याप्त छैन — एउटा मर्मत 50 पर्छ।", "कॉइन पर्याप्त नहीं — एक मरम्मत के 50 चाहिए।")
add("streakRepairDeclined", "Repair was declined by the server.", "सर्भरले मर्मत अस्वीकार गर्यो।", "सर्वर ने मरम्मत अस्वीकार कर दी।")
add("streakWagerAlreadyRunning", "You already have a wager running.", "तपाईंको पहिले नै दाउ चलिरहेको छ।", "आपकी एक शर्त पहले से चल रही है।")
add("streakWagerMinStake", "The minimum stake is 50 coins.", "न्यूनतम दाउ 50 क्विन हो।", "न्यूनतम शर्त 50 कॉइन है।")
add("streakWagerTooShort", "A wager must run for at least 3 days.", "दाउ कम्तीमा 3 दिन चल्नुपर्छ।", "शर्त कम से कम 3 दिन चलनी चाहिए।")
add("streakWagerNoCoins", "Not enough coins for that stake.", "त्यो दाउका लागि क्विन पर्याप्त छैन।", "उस शर्त के लिए कॉइन पर्याप्त नहीं।")
add("streakWagerDuplicate", "That wager was already submitted — pull to refresh.", "त्यो दाउ पहिले नै पेश भइसकेको छ — ताजा गर्न तान्नुहोस्।", "वह शर्त पहले ही सबमिट हो चुकी है — रिफ्रेश के लिए नीचे खींचें।")
add("streakWagerNotOpened", "Wager could not be opened.", "दाउ खोल्न सकिएन।", "शर्त नहीं खोली जा सकी।")
add("streakRepairUpToDate", "No missed day to repair — you are up to date.", "मर्मत गर्ने छुटेको दिन छैन — तपाईं अपडेट हुनुहुन्छ।", "मरम्मत के लिए कोई छोड़ा दिन नहीं — आप अप-टू-डेट हैं।")
add("streakRepairMonthlyUse", "Monthly repair limit reached ({count} used).", "मासिक मर्मत सीमा पुगी ({count} प्रयोग)।", "मासिक मरम्मत सीमा पूरी ({count} उपयोग)।", ["count"])
add("streakRepairCosts50", "A repair costs 50 coins — top up first.", "एउटा मर्मत 50 क्विन लिन्छ — पहिले टपअप गर्नुहोस्।", "एक मरम्मत में 50 कॉइन लगते हैं — पहले टॉप-अप करें।")
add("streakRepairUnavailableNow", "No repair available right now.", "अहिले मर्मत उपलब्ध छैन।", "अभी मरम्मत उपलब्ध नहीं।")

# ── battle matchmaking phases ───────────────────────────────────────────────
add("battlePhaseSecuring", "Securing connection…", "जडान सुरक्षित गर्दै…", "कनेक्शन सुरक्षित कर रहे हैं…")
add("battlePhaseConnecting", "Connecting to realtime…", "रियलटाइममा जोडिँदै…", "रियलटाइम से जुड़ रहे हैं…")
add("battlePhaseSearching", "Searching for opponent…", "प्रतिस्पर्धी खोज्दै…", "प्रतिद्वंद्वी खोज रहे हैं…")
add("battlePhaseMatchFailed", "Match failed", "खेल असफल भयो", "मैच विफल हुआ")
add("battlePhasePreparing", "Preparing battle…", "लडाइँ तयार गर्दै…", "बैटल तैयार कर रहे हैं…")

# ── content-quiz generation states ──────────────────────────────────────────
add("contentQuizReadyEmpty", "Ready, but no questions were returned", "तयार, तर कुनै प्रश्न फर्काइएन", "तैयार, लेकिन कोई प्रश्न नहीं लौटा")
add("contentQuizReady", "Ready to take", "गर्न तयार", "शुरू करने के लिए तैयार")
add("contentQuizGenerating", "Being prepared…", "तयार गरिँदै…", "तैयार किया जा रहा है…")
add("contentQuizFailed", "Could not be generated", "बनाउन सकिएन", "बनाया नहीं जा सका")
add("contentQuizPending", "Waiting to be prepared", "तयार हुन पर्खँदै", "तैयार होने का इंतज़ार")

# ── difficulty bands ────────────────────────────────────────────────────────
add("difficultyEasy", "Easy", "सजिलो", "आसान")
add("difficultyMedium", "Medium", "मध्यम", "मध्यम")
add("difficultyHard", "Hard", "कठिन", "कठिन")
add("difficultyExpert", "Expert", "विशेषज्ञ", "विशेषज्ञ")
add("difficultyMixed", "Mixed", "मिश्रित", "मिश्रित")

# ── shared section header + app lock prompts ────────────────────────────────
add("todayTitle", "Today", "आज", "आज")
add("appLockPromptTitle", "Unlock LoveMCQ", "LoveMCQ खोल्नुहोस्", "LoveMCQ अनलॉक करें")
add("appLockPromptReason", "Authenticate to continue", "जारी राख्न प्रमाणीकरण गर्नुहोस्", "जारी रखने के लिए प्रमाणित करें")
add("notificationChannelDaily", "Daily Quiz", "दैनिक क्विज", "डेली क्विज़")

# ── the lifelines ───────────────────────────────────────────────────────────
add("lifelineWrongRemoved", "{count} wrong option(s) removed.", "{count} गलत विकल्प हटाइयो।", "{count} गलत विकल्प हटा दिए गए।", ["count"])
add("lifelineCorrectAnswer", "Correct answer: {answer}", "सही उत्तर: {answer}", "सही उत्तर: {answer}", ["answer"])
add("lifelineTimeAdded", "+{seconds}s added.", "+{seconds}s थपियो।", "+{seconds}s जोड़ा गया।", ["seconds"])
add("lifelineTimerFrozen", "Timer frozen for {seconds}s.", "{seconds}s को लागि टाइमर फ्रिज।", "{seconds}s के लिए टाइमर फ्रीज़।", ["seconds"])
add("lifelineShieldActive", "Shield active — one wrong answer forgiven.", "सिड सक्रिय — एउटा गलत उत्तर क्षमा हुन्छ।", "शील्ड सक्रिय — एक गलत उत्तर माफ।")
add("lifelineDoubleXp", "Double XP active on the next correct answer.", "अर्को सही उत्तरमा दोहोरो XP सक्रिय।", "अगले सही उत्तर पर डबल XP सक्रिय।")
add("lifelineAudiencePoll", "Audience poll coming up.", "अर्डियन्स पोल आउँदैछ।", "ऑडियंस पोल आने वाला है।")
add("lifelineSecondChance", "Second chance saved for this question.", "यो प्रश्नका लागि दोस्रो मौका सुरक्षित भयो।", "इस प्रश्न के लिए दूसरा मौका सहेज लिया गया।")
add("lifelineNotEnoughCoins", "Not enough coins.", "पर्याप्त क्विन छैन।", "पर्याप्त कॉइन नहीं।")
add("lifelineNotValidForQuestion", "Not valid for this question.", "यो प्रश्नका लागि मान्य छैन।", "इस प्रश्न के लिए मान्य नहीं।")
add("lifelineAlreadyUsed", "Already used on this attempt.", "यो प्रयासमा पहिले नै प्रयोग भइसकेको छ।", "इस प्रयास में पहले ही उपयोग हो चुका है।")
add("lifelineNotAvailable", "Not available for this attempt.", "यो प्रयासमा उपलब्ध छैन।", "इस प्रयास के लिए उपलब्ध नहीं।")
add("lifelineTryAgain", "Please try again.", "कृपया फेरि प्रयास गर्नुहोस्।", "कृपया फिर से कोशिश करें।")
add("lifelineNeedsCoins", "Needs {cost} coins (you have {balance})", "{cost} क्विन चाहिन्छ (तपाईंसँग {balance} छ)", "{cost} कॉइन चाहिए (आपके पास {balance} हैं)", ["cost", "balance"])
add("lifelineUnavailableNow", "Unavailable right now", "अहिले उपलब्ध छैन", "अभी उपलब्ध नहीं")

# ── the streak ──────────────────────────────────────────────────────────────
add("streakAtRisk", "At risk — complete a quiz before midnight to keep {days} days alive.", "जोखिममा — {days} दिन जोगाउन मध्यरात्रिभन्दा पहिले एउटा क्विज़ पूरा गर्नुहोस्।", "जोखिम में — {days} दिन बचाउने के लिए मध्यरात्रि से पहले एक क्विज़ पूरा करें।", ["days"])
add("streakCompleteToGrow", "Complete today's quiz to grow your streak.", "स्ट्रिक बढाउन आजको क्विज़ पूरा गर्नुहोस्।", "स्ट्रीक बढ़ाने के लिए आज का क्विज़ पूरा करें।")
add("streakTierLegend", "Legend 100+", "लिजेन्ड १००+", "लीजेंड 100+")
add("streakTierChampion", "Champion 30+", "च्याम्पियन ३०+", "चैंपियन 30+")
add("streakTierWarrior", "Warrior 7+", "वारियर ७+", "वॉरियर 7+")
add("streakTierStarter", "Starter", "स्टार्टर", "स्टार्टर")
add("streakCheckingRepair", "Checking repair eligibility…", "मर्मत योग्यता जाँच्दै…", "मरम्मत योग्यता जांच रहे हैं…")
add("streakMissedDayGeneric", "You missed a day. Repair it now to keep the streak.", "तपाईंले एक दिन छुटाउनुभयो। स्ट्रिक जोगाउन अहिले मर्मत गर्नुहोस्।", "आपने एक दिन छोड़ा। स्ट्रीक बचाने के लिए अभी मरम्मत करें।")
add(
    "streakMissedDayWhen",
    "You missed {when}. Repair it now to keep the streak.",
    "तपाईंले {when} छुटाउनुभयो। स्ट्रिक जोगाउन अहिले मर्मत गर्नुहोस्।",
    "आपने {when} छोड़ा। स्ट्रीक बचाने के लिए अभी मरम्मत करें।",
    ["when"],
)
# No `{plural}` placeholder: an English suffix cannot be injected into Nepali
# or Hindi. The whole message is translated instead, in all three locales.
add(
    "streakInsuranceBankedCount",
    "Banked {count} of {max} insurance tokens",
    "{max} मध्ये {count} बीमा टोकन जम्मा गरियो",
    "{max} में से {count} बीमा टोकन जमा किए गए",
    ["count", "max"],
)
add(
    "streakInsuranceExplain",
    "Bank a token and it auto-repairs one missed day for you. Up to {max} at a time.",
    "टोकन बचत राख्नुहोस्, तपाईंका लागि एउटा छुटेको दिन आफैँ मर्मत हुन्छ। एकैपटक बढीमा {max}।",
    "टोकन जमा करें, यह आपके लिए एक छूटा दिन अपने आप मरम्मत कर देता है। एक बार में अधिकतम {max}।",
    ["max"],
)
add("streakInsuranceUnavailable", "Insurance is not available on your account yet.", "तपाईंको खातामा अहिले बीमा उपलब्ध छैन।", "आपके खाते में अभी बीमा उपलब्ध नहीं है।")
# Success copy for the streak self-service actions. These were positional
# fallbacks to `_toast(...)`, which the coverage scanner cannot see.
add("streakRepairedSuccess", "Streak repaired!", "स्ट्रिक मर्मत भयो!", "स्ट्रीक ठीक हो गया!")
add("streakInsuranceBought", "Insurance bought!", "बीमा किनियो!", "बीमा खरीदा गया!")
add("streakInsuranceUsed", "Insurance used — streak restored!", "बीमा प्रयोग भयो — स्ट्रिक पुनर्स्थापित!", "बीमा इस्तेमाल हुआ — स्ट्रीक बहाल!")
add("streakWagerStarted", "Wager started — good luck!", "दाउ सुरु भयो — शुभकामना!", "शर्त शुरू — शुभकामनाएँ!")

add("streakNoInsuranceToUse", "No insurance available to use.", "प्रयोग गर्नुपर्ने कुनै बीमा बाँकी छैन।", "उपयोग करने योग्य कोई बीमा बाकी नहीं है।")
# ── the privacy screen ──────────────────────────────────────────────────────
add(
    "privacyUnreachable",
    "We could not reach the server to show what is stored about this device.",
    "यो यन्त्रमा के सुरक्षित छ देखाउन सर्भरसम्म पुग्न सकिएन।",
    "इस डिवाइस पर क्या सहेजा है दिखाने के लिए हम सर्वर तक नहीं पहुँच सके।",
)
add(
    "privacyUnreadable",
    "We could not read what is stored about this device. Your local choices are unaffected.",
    "यो यन्त्रमा के सुरक्षित छ पढ्न सकिएन। तपाईंका स्थानीय विकल्पमा असर पर्दैन।",
    "हम इस डिवाइस पर सहेजा क्या है पढ़ नहीं सके। आपके स्थानीय विकल्प अप्रभावित नहीं हैं।",
)
add(
    "privacyEraseViaAccount",
    "This profile is linked to your account, so erasing it is handled by the account deletion flow. Use Delete account in Settings to remove everything.",
    "यो प्रोफाइल तपाईंको खातासँग जोडिएको छ, त्यसैले यो मेटाउने काम खाता मेटाउने प्रक्रियाले गर्छ। सबै हटाउन सेटिङमा खाता मेटाउनुहोस् प्रयोग गर्नुहोस्।",
    "यह प्रोफ़ाइल आपके खाते से जुड़ा है, इसलिए इसे मिटाने का काम खाता हटाने की प्रक्रिया करती है। सब कुछ हटाने के लिए सेटिंग में खाता मिटाएं का उपयोग करें।",
)
add(
    "privacyLocalConsentNote",
    "Analytics, functional and marketing consent are stored on this device and applied immediately, independently of the anonymous profile above.",
    "विश्लेषण, कार्यक्षम र प्रचारको सहमति यस यन्त्रमा सुरक्षित रहन्छ र तुरुन्तै लागू हुन्छ, माथिको अनाम प्रोफाइलबाट स्वतन्त्र।",
    "विश्लेषण, कार्यक्षम और प्रचार की सहमति इस डिवाइस पर सहेजी जाती है और तुरंत लागू होती है, ऊपर के अनाम प्रोफ़ाइल से स्वतंत्र।",
)
add("privacyNoChoiceYet", "You have not made a choice yet.", "तपाईंले अझै कुनै छनोट गर्नुभएको छैन।", "आपने अभी तक कोई चयन नहीं किया है।")

# ── the settings sections ───────────────────────────────────────────────────
add("settingsLanguageSection", "Language", "भाषा", "भाषा")
add("settingsSecuritySection", "Security", "सुरक्षा", "सुरक्षा")
add("settingsAiSection", "AI", "AI", "AI")
add("settingsAccountSection", "Account", "खाता", "खाता")

# ── the books ───────────────────────────────────────────────────────────────
add("bookPageRangeOpen", "p. {start}+", "पृष्ठ {start}+", "पृष्ठ {start}+", ["start"])
add("bookPageRangeSingle", "p. {page}", "पृष्ठ {page}", "पृष्ठ {page}", ["page"])
add("bookPageRange", "p. {start}–{end}", "पृष्ठ {start}–{end}", "पृष्ठ {start}–{end}", ["start", "end"])
add("bookSessionNotCounted", "This reading session was not counted.", "यो पढाइ सत्र गनिनेन।", "यह पढ़ने का सत्र गिना नहीं गया।")
add(
    "bookSessionNotCountedReason",
    "This reading session was not counted: {reason}",
    "यो पढाइ सत्र गनिनेन: {reason}",
    "यह पढ़ने का सत्र गिना नहीं गया: {reason}",
    ["reason"],
)
add("bookPagesCount", "{count} pages", "{count} पृष्ठ", "{count} पृष्ठ", ["count"])
add("bookChaptersCount", "{count} chapters", "{count} अध्याय", "{count} अध्याय", ["count"])
add("bookReadingTime", "{count} h", "{count} घ", "{count} घं", ["count"])
add("bookCoinsCount", "{count} coins", "{count} क्विन", "{count} कॉइन", ["count"])
add("bookFormulasCount", "{count} formulas", "{count} सूत्र", "{count} सूत्र", ["count"])
add("bookNumericalsCount", "{count} numericals", "{count} सङ्ख्यात्मक", "{count} संख्यात्मक", ["count"])
add("bookFreePreview", "Free preview", "निःशुल्क झलक", "मुफ़्त झलक")

# ── the password policy ─────────────────────────────────────────────────────
add("authPasswordTooShort", "Use at least {count} characters.", "कम्तीमा {count} अक्षर प्रयोग गर्नुहोस्।", "कम से कम {count} अक्षर उपयोग करें।", ["count"])
add("authPasswordConfirmRequired", "Re-enter your new password.", "आफ्नो नयाँ पासवर्ड फेरि लेख्नुहोस्।", "अपना नया पासवर्ड फिर से दर्ज करें।")
add("authPasswordMismatch", "The two passwords do not match.", "दुवै पासवर्ड मिल्दैनन्।", "दोनों पासवर्ड मेल नहीं खाते।")

# ── the missions ────────────────────────────────────────────────────────────
add("gameClaimedCoins", "Claimed {coins} coins", "{coins} क्विन दावी गरियो", "{coins} कॉइन दावा किए", ["coins"])
add("gameNothingClaimable", "Nothing was claimable", "दावी गर्नुपर्ने केही थिएन", "दावा करने योग्य कुछ नहीं था")
add(
    "gameClaimedMission",
    "Claimed {count} mission{plural} for {coins} coins",
    "{coins} क्विनका लागि {count} मिसन{plural} दावी गरियो",
    "{coins} कॉइन के लिए {count} मिशन{plural} दावा किए",
    ["count", "plural", "coins"],
)

# ── the share copy ──────────────────────────────────────────────────────────
add("homeCalculatorsCount", "{count} Calculators", "{count} क्यालकुलेटर", "{count} कैलकुलेटर", ["count"])
add("libraryUnlockFree", "Unlock (Free)", "खोल्नुहोस् (निःशुल्क)", "खोलें (मुफ़्त)")
add("libraryUnlockCoins", "Unlock • {coins} coins", "खोल्नुहोस् • {coins} क्विन", "खोलें • {coins} कॉइन", ["coins"])
add("quizQuestionsPlus", "{count}+ questions", "{count}+ प्रश्न", "{count}+ प्रश्न", ["count"])
add("quizQuestionsCount", "{count} questions", "{count} प्रश्न", "{count} प्रश्न", ["count"])
add("socialReferralApplied", "Referral code applied.", "रेफरल कोड लागू भयो।", "रेफ़रल कोड लागू हो गया।")
add(
    "socialReferralRejected",
    "That code could not be applied. It may already have been used.",
    "त्यो कोड लागू गर्न सकिएन। पहिले नै प्रयोग भएको हुन सक्छ।",
    "वह कोड लागू नहीं हो सका। यह पहले से उपयोग किया जा चुका है।",
)
add("socialTryThis", "Try this on LoveMCQ", "LoveMCQ मा यो प्रयास गर्नुहोस्", "LoveMCQ पर यह आज़माएं")
add("socialShareInvite",
    "Use my code {code} on LoveMCQ — civil engineering calculators and Loksewa MCQs.\n{url}",
    "LoveMCQ मा मेरो कोड {code} प्रयोग गर्नुहोस् — सिभिल इन्जिनियरिङ क्यालकुलेटर र लोकसेवा प्रश्नहरू।\n{url}",
    "LoveMCQ पर मेरा कोड {code} का उपयोग करें — सिविल इंजीनियरिंग कैलकुलेटर और लोकसेवा प्रश्न।\n{url}",
    ["code", "url"],
)
add(
    "tutorRetrievalFailed",
    "Retrieval temporarily failed — showing deterministic plan.",
    "खोज अस्थायी रूपमा असफल भयो — निश्चित योजना देखाइदैछौं।",
    "पुनर्प्राप्ति अस्थायी रूप से विफल — निश्चित योजना दिखा रहे हैं।",
)
add(
    "tutorDegradedNote",
    "Answers may be less personalized (degraded).",
    "उत्तरहरू व्यक्तिगतभन्दा कम हुन सक्छन् (सीमित)।",
    "उत्तर कम व्यक्तिगत हो सकते हैं (सीमित)।",
)
add("eiceSectionFailed", "Could not load this section. {reason}", "यो खण्ड लोड गर्न सकिएन। {reason}", "यह हिस्सा लोड नहीं हो सका। {reason}", ["reason"])
add(
    "numericalNotCorrect",
    "Not correct. Try again or view the worked solution.",
    "गलत छ। फेरि प्रयास गर्नुहोस् वा चरणबद्ध समाधान हेर्नुहोस्।",
    "गलत है। फिर से कोशिश करें या चरणबद्ध हल देखें।",
)
add(
    "quizAnswerSavedNote",
    "Answer saved — the breakdown unlocks on the results screen.",
    "उत्तर सुरक्षित भयो — विवरण नतिजाको स्क्रिनमा खुल्छ।",
    "उत्तर सहेज लिया गया — विवरण परिणाम स्क्रीन पर खुलेगा।",
)
add(
    "quizShareResult",
    "I scored {correct}/{total} ({percent}%) on \"{title}\" — {grade}! "
    "XP +{xp}, Coins +{coins} via LoveMCQ (BiSaaS). Try: https://lovemcq.com",
    "मैले \"{title}\" मा {correct}/{total} ({percent}%) अंक गरें — {grade}! "
    "XP +{xp}, क्विन +{coins} LoveMCQ (BiSaaS) बाट। प्रयास: https://lovemcq.com",
    "मैंने \"{title}\" पर {correct}/{total} ({percent}%) अंक किए — {grade}! "
    "XP +{xp}, कॉइन +{coins} LoveMCQ (BiSaaS) से। आज़माएं: https://lovemcq.com",
    ["correct", "total", "percent", "title", "grade", "xp", "coins"],
)
add("quizGradeExcellent", "Excellent", "उत्कृष्ट", "बहुत बढ़िया")
add("quizGradeGoodJob", "Good Job", "राम्रो काम", "अच्छा काम")
add("quizGradeKeepPracticing", "Keep Practicing", "अभ्यास जारी राख्नुहोस्", "अभ्यास जारी रखें")
add("quizDefaultTitle", "LoveMCQ Quiz", "LoveMCQ क्विज़", "LoveMCQ क्विज़")
add("syllabusTopicsLoaded", "topics loaded", "विषय लोड भए", "विषय लोड हुए")
add("syllabusTopicsLabel", "topics", "विषय", "विषय")
add("quizIntroGradesInstantly", "Server grades your answer instantly.", "सर्भरले तपाईंको उत्तर तुरुन्तै अंकित गर्छ।", "सर्वर आपके उत्तर को तुरंत अंकित करता है।")
# The attempt screen shows a pending verdict until the whole attempt is
# finished, so neither rule may promise per-answer XP. The server owns the
# score; these two bullets describe what it actually does.
add(
    "quizIntroCorrectRule",
    "Your correct answers are scored by the server at the end.",
    "तपाईंका सही उत्तर सर्भरले अन्त्यमा अंकित गर्छ।",
    "आपके सही उत्तरों को सर्वर अंत में अंकित करता है।",
)
add(
    "quizIntroWrongRule",
    "Nothing is deducted during the quiz — rewards follow the final score.",
    "क्विज़का बीचमा केही कटौती हुँदैन — पुरस्कार अन्तिम अंकमा निर्भर गर्छ।",
    "क्विज़ के दौरान कुछ नहीं कटता — इनाम अंतिम स्कोर पर निर्भर करता है।",
)
add("quizIntroBackRule", "Tap the back button to exit (progress lost).", "बाहिर निस्कन पछाडि बटन थिच्नुहोस् (प्रगति हराउँछ)।", "बाहर निकलने के लिए बैक बटन दबाएं (प्रगति चली जाएगी)।")
add("tutorExampleProctor", "Explain proctor compaction simply", "प्रोक्टर कम्प्याक्सन सरल भाषामा बुझाउनुहोस्", "प्रोक्टर कम्पैक्शन आसान भाषा में समझाएं")
add("tutorExamplePlanWeek", "Help me plan this week", "यो हप्ताको योजना बनाउन मद्दत गर्नुहोस्", "इस सप्ताह की योजना बनाने में मदद करें")

# ── the error catalogue ─────────────────────────────────────────────────────
# Every one of these reaches the user when something fails, and they are the
# most-read strings in the app after the navigation.
add("privacyLinkedToAccount", "Linked to an account", "खातासँग जोडिएको", "खाते से जुड़ा")
add("authPasswordRequired", "Enter a new password.", "नयाँ पासवर्ड लेख्नुहोस्।", "नया पासवर्ड दर्ज करें।")
add(
    "forceUpdateUnsupportedLatest",
    "This version of LoveMCQ is no longer supported. Please update to the latest version to continue.",
    "यो LoveMCQ संस्करण अब समर्थित छैन। जारी राख्न कृपया नवीनतम संस्करणमा अद्यावधिक गर्नुहोस्।",
    "यह LoveMCQ संस्करण अब समर्थित नहीं है। जारी रखने के लिए कृपया नवीनतम संस्करण पर अपडेट करें।",
)
add(
    "forceUpdateUnsupportedVersion",
    "This version of LoveMCQ is no longer supported. Please update to version {version} or later to continue.",
    "यो LoveMCQ संस्करण अब समर्थित छैन। जारी राख्न कृपया {version} वा त्यसभन्दा पछिल्लो संस्करणमा अद्यावधिक गर्नुहोस्।",
    "यह LoveMCQ संस्करण अब समर्थित नहीं है। जारी रखने के लिए कृपया {version} या उससे नए संस्करण पर अपडेट करें।",
    ["version"],
)
add("routeNotFound", "Route not found: {path}", "मार्ग फेला परेन: {path}", "रूट नहीं मिला: {path}", ["path"])

# ── the last hardcoded-fallback sweep (2026-10) ──────────────────────────────
# Fallback copy in data sources, DTOs and `??` chains — the strings a user
# reads exactly when something has already gone wrong.
add("errAuthLoginFailed", "Login failed", "लगइन असफल भयो।", "लॉगिन विफल हुआ।")
add("errAuthRegisterFailed", "Registration failed", "दर्ता असफल भयो।", "रजिस्ट्रेशन विफल हुआ।")
add("errAuthRefreshFailed", "Token refresh failed", "टोकन नवीकरण असफल भयो।", "टोकन रिफ्रेश विफल हुआ।")
add("errAuthSocialSignInFailed", "Social sign-in failed", "सोशल साइन-इन असफल भयो।", "सोशल साइन-इन विफल हुआ।")
add("errNetworkDuringAuth", "Could not reach the server. Try again.", "सर्भरसम्म पुग्न सकिएन। फेरि प्रयास गर्नुहोस्।", "सर्वर तक नहीं पहुँच सके। फिर से कोशिश करें।")
add("quizCompleteTitle", "Quiz Complete", "क्विज सम्पन्न", "क्विज़ पूर्ण")
add("quizShareTitleFallback", "LoveMCQ Quiz", "LoveMCQ क्विज", "LoveMCQ क्विज़")
add("profileFallbackName", "Engineer", "इन्जिनियर", "इंजीनियर")
add("aiKeysHealthUnknown", "unknown", "अज्ञात", "अज्ञात")
add("lifelineModeLocked", "Not available in this mode", "यो मोडमा उपलब्ध छैन", "इस मोड में उपलब्ध नहीं")
add("lifelineCostShort", "{name} · {coins} coins", "{name} · {coins} क्विन", "{name} · {coins} कॉइन", ["name", "coins"])
add("calcResultServer", "Calculated (server)", "सर्भरबाट गणना भयो", "सर्वर से गणना हुई")
add("formulaTitleFallback", "Formula", "सूत्र", "सूत्र")
add("stepLabelFallback", "Step {index}", "चरण {index}", "चरण {index}", ["index"])
add("economyPurchased", "Purchased {name}", "{name} किनियो", "{name} खरीदा गया", ["name"])
add("homeFeaturedCourse", "Featured course", "चुनिएको कोर्स", "चुनिंदा कोर्स")
add(
    "battleNoQuestionsFromServer",
    "The server opened the match without sending any questions, so there is nothing to play.",
    "सर्भरले कुनै प्रश्न नपठाई खेल खोल्यो, त्यसैले खेल्न केही छैन।",
    "सर्वर ने बिना कोई प्रश्न भेजे मैच खोला, इसलिए खेलने के लिए कुछ नहीं है।",
)
add("socialShareLinkMissing", "That share link could not be found.", "त्यो सेयर लिंक फेला परेन।", "वह शेयर लिंक नहीं मिला।")
add(
    "socialShareMomentFallback",
    "I just made progress on LoveMCQ — civil engineering calculators and Loksewa MCQs.",
    "मैले भर्खरै LoveMCQ मा प्रगति गरें — सिभिल इन्जिनियरिङ क्यालकुलेटर र लोकसेवा प्रश्नहरू।",
    "मैंने अभी LoveMCQ पर प्रगति की — सिविल इंजीनियरिंग कैलकुलेटर और लोकसेवा प्रश्न।",
)
add("streakInsuranceFailed", "Insurance could not be bought.", "बीमा किन्न सकिएन।", "बीमा नहीं खरीदा जा सका।")
add("libraryReviewFailed", "Review failed", "समीक्षा असफल भयो", "समीक्षा विफल हुई")
add("libraryAnonymousAuthor", "Anonymous", "बेनाम", "गुमनाम")
add("leaderboardTierBronze", "Bronze", "कांसा", "कांस्य")
add("syllabusUntitled", "Untitled syllabus", "शीर्षकविहीन पाठ्यक्रम", "शीर्षकहीन पाठ्यक्रम")
add("liveEventFallbackTitle", "Live Event", "प्रत्यक्ष कार्यक्रम", "लाइव कार्यक्रम")
add("contestFallbackTitle", "Contest", "प्रतियोगिता", "प्रतियोगिता")
add("contestTitleNumbered", "Contest #{id}", "प्रतियोगिता #{id}", "प्रतियोगिता #{id}", ["id"])
add("contestUserNumbered", "User #{id}", "प्रयोगकर्ता #{id}", "उपयोगकर्ता #{id}", ["id"])
add("liveEventTitleNumbered", "Live Event #{id}", "प्रत्यक्ष कार्यक्रम #{id}", "लाइव कार्यक्रम #{id}", ["id"])
add("trackTitleNumbered", "Track #{id}", "ट्र्याक #{id}", "ट्रैक #{id}", ["id"])
add("knowledgeAtomNumbered", "Knowledge Atom #{id}", "ज्ञान एटम #{id}", "ज्ञान एटम #{id}", ["id"])

# ── organizations (tenancy) ──────────────────────────────────────────────────
# ADR-002 renames the user-facing word to "organization"; the API calls it a
# tenant and keeps doing so. These strings never say "tenant", and the error
# copy is an instruction (sign in again) rather than a diagnosis.
add("errTenantMismatch", "This session is signed in to a different organization. Sign in again to continue.", "यो सत्र फरक संस्थामा साइन इन छ। जारी राख्न फेरि साइन इन गर्नुहोस्।", "यह सत्र किसी दूसरे संगठन में साइन इन है। जारी रखने के लिए फिर से साइन इन करें।")
add("errTenantInactive", "This organization is no longer active.", "यो संस्था अब सक्रिय छैन।", "यह संगठन अब सक्रिय नहीं है।")

# ── organization switcher (TN-09) ───────────────────────────────────────────
# ADR-002 says "organization" in product copy; the API still says tenant. The
# switcher is only reachable when a truthful list exists — these strings are
# the surface for that list and for the two ways a tenant request can fail.
add("organization", "Organization", "संस्था", "संगठन")
add("organizationSwitchTitle", "Switch organization", "संस्था परिवर्तन गर्नुहोस्", "संगठन बदलें")
add("organizationSwitchSubtitle", "Choose which organization this app should use.", "यो एपले कुन संस्था प्रयोग गर्ने हो छान्नुहोस्।", "चुनें कि यह ऐप किस संगठन का उपयोग करे।")
add("organizationCurrent", "Current organization", "हालको संस्था", "वर्तमान संगठन")
add("organizationNone", "No organization selected", "कुनै संस्था छानिएको छैन", "कोई संगठन चयनित नहीं")
add("organizationUnavailable", "No organizations are available on this device.", "यो उपकरणमा कुनै संस्था उपलब्ध छैन।", "इस डिवाइस पर कोई संगठन उपलब्ध नहीं है।")
add("organizationSignInAgain", "Sign in again", "फेरि साइन इन गर्नुहोस्", "फिर से साइन इन करें")
add("organizationMismatchTitle", "Organization mismatch", "संस्था मेल खाएन", "संगठन मेल नहीं खाया")
add("organizationMismatchBody", "This session no longer matches the organization you selected. Sign in again to continue.", "यो सत्र तपाईंले छान्नुभएको संस्थासँग अब मेल खाँदैन। जारी राख्न फेरि साइन इन गर्नुहोस्।", "यह सत्र अब आपके चयनित संगठन से मेल नहीं खाता। जारी रखने के लिए फिर से साइन इन करें।")
add("organizationInactiveTitle", "Organization unavailable", "संस्था उपलब्ध छैन", "संगठन उपलब्ध नहीं")
add("organizationInactiveBody", "This organization has been deactivated. Contact your administrator.", "यो संस्था निष्क्रिय गरिएको छ। आफ्नो प्रशासकलाई सम्पर्क गर्नुहोस्।", "यह संगठन निष्क्रिय कर दिया गया है। अपने प्रशासक से संपर्क करें।")
add("organizationNowUsing", "Now using {name}", "अब {name} प्रयोग हुँदैछ", "अब {name} का उपयोग हो रहा है", ["name"])
add("organizationRequired", "Choose an organization to continue.", "जारी राख्न संस्था छान्नुहोस्।", "जारी रखने के लिए संगठन चुनें।")

# ── global tenant gate ────────────────────────────────────────────────────────
# The interceptor records TENANT_MISMATCH / TENANT_INACTIVE in TenantStore and
# the gate above the router takes over the whole surface. Product copy says
# "workspace"/"organization", never the API word "tenant".
add("tenantGateMismatchTitle", "Choose your workspace again", "आफ्नो संस्था फेरि छान्नुहोस्", "अपना कार्यक्षेत्र फिर से चुनें")
add("tenantGateMismatchBody", "We could not confirm which workspace you are using. Sign in again to choose it.", "तपाईं कुन संस्था प्रयोग गर्दै हुनुहुन्छ भनी पुष्टि गर्न सकिएन। छान्न फेरि साइन इन गर्नुहोस्।", "हमें पता नहीं चल सका कि आप किस कार्यक्षेत्र का उपयोग कर रहे हैं। चुनने के लिए फिर से साइन इन करें।")
add("tenantGateInactiveTitle", "Workspace closed", "संस्था बन्द", "कार्यक्षेत्र बंद")
add("tenantGateInactiveBody", "This workspace is no longer active. Contact your administrator for help.", "यो संस्था अब सक्रिय छैन। सहायताका लागि आफ्नो प्रशासकलाई सम्पर्क गर्नुहोस्।", "यह कार्यक्षेत्र अब सक्रिय नहीं है। सहायता के लिए अपने प्रशासक से संपर्क करें।")
add("tenantGateInactiveNamed", "The workspace \"{name}\" is closed. Contact your administrator for help.", "\"{name}\" संस्था बन्द छ। सहायताका लागि आफ्नो प्रशासकलाई सम्पर्क गर्नुहोस्।", "\"{name}\" कार्यक्षेत्र बंद है। सहायता के लिए अपने प्रशासक से संपर्क करें।", ["name"])
add("tenantGateSignOut", "Sign out", "साइन आउट", "साइन आउट")

# ── Arcade ───────────────────────────────────────────────────────────────────
# Three server-backed run modes (survival / lightning / true-or-false). The
# copy never claims instant right/wrong: the API withholds grading until the
# attempt completes, so the run says "answer saved" and the score appears at
# the end. That is a promise the client can keep.
add("arcadeTitle", "Arcade", "आर्केड", "आर्केड")
add("arcadeSubtitle", "Short, timed runs. The server scores every answer.", "छोटा, समयबद्ध राउन्ड। हरेक उत्तर सर्भरले स्कोर गर्छ।", "छोटे, समयबद्ध राउंड। हर उत्तर सर्वर स्कोर करता है।")
add("arcadeServerScored", "Server-scored", "सर्भर-स्कोर", "सर्वर-स्कोर")
add("arcadeSurvivalTitle", "Survival", "सर्वाइभल", "सर्वाइवल")
add("arcadeSurvivalBody", "Endless run — one wrong answer ends it.", "अन्त्यहीन रन — एउटा गलत उत्तरले अन्त्य गर्छ।", "अंतहीन रन — एक गलत उत्तर इसे समाप्त कर देता है।")
add("arcadeLightningTitle", "Lightning", "लाइटनिङ", "लाइटनिंग")
add("arcadeLightningBody", "Ten questions, five seconds each.", "दस प्रश्न, प्रत्येकमा पाँच सेकेन्ड।", "दस प्रश्न, हर एक के लिए पाँच सेकंड।")
add("arcadeTrueFalseTitle", "True or False", "सही वा गलत", "सही या गलत")
add("arcadeTrueFalseBody", "Thirty rapid prompts, five seconds each.", "तीस छिटो प्रश्न, प्रत्येकमा पाँच सेकेन्ड।", "तीस तेज़ प्रश्न, हर एक के लिए पाँच सेकंड।")
add("arcadeRuleQuestions", "{count} questions", "{count} प्रश्न", "{count} प्रश्न", ["count"])
add("arcadeRuleSeconds", "{seconds}s per question", "प्रति प्रश्न {seconds} सेकेन्ड", "प्रति प्रश्न {seconds} सेकंड", ["seconds"])
add("arcadeRuleUntilMiss", "One miss ends the run", "एक गल्तीले रन अन्त्य हुन्छ", "एक गलती रन समाप्त करती है")
add("arcadeAnyCategory", "Any category", "कुनै पनि श्रेणी", "कोई भी श्रेणी")
add("arcadeChooseCategory", "Choose a category", "श्रेणी छान्नुहोस्", "श्रेणी चुनें")
add("arcadeChooseCourse", "Pick a course", "कोर्स छान्नुहोस्", "कोर्स चुनें")
add("arcadeCategoryClear", "Clear", "हटाउनुहोस्", "हटाएँ")
add("arcadeCategoryHint", "Optional — scopes every mode.", "वैकल्पिक — सबै मोडमा लागू।", "वैकल्पिक — सभी मोड पर लागू।")
add("arcadeCategoryError", "Categories could not be loaded.", "श्रेणीहरू लोड हुन सकेनन्।", "श्रेणियाँ लोड नहीं हो सकीं।")
add("arcadeStartRun", "Start run", "रन सुरु गर्नुहोस्", "रन शुरू करें")
add("arcadeStarting", "Starting…", "सुरु हुँदैछ…", "शुरू हो रहा है…")
add("arcadeQuestionProgress", "Question {current} of {total}", "प्रश्न {current} / {total}", "प्रश्न {current} / {total}", ["current", "total"])
add("arcadeTimeLeft", "{seconds}s left", "{seconds} सेकेन्ड बाँकी", "{seconds} सेकंड शेष", ["seconds"])
add("arcadeTimeUp", "Time's up", "समय सकियो", "समय समाप्त")
add("arcadeAnswerSaved", "Answer saved — the score unlocks at the end.", "उत्तर सुरक्षित — स्कोर अन्त्यमा खुल्छ।", "उत्तर सहेजा गया — स्कोर अंत में खुलेगा।")
add("arcadeQuitTitle", "Leave this run?", "यो रन छोड्ने?", "यह रन छोड़ें?")
add("arcadeQuitBody", "The attempt will be abandoned and will not be scored.", "प्रयास रद्द हुनेछ र स्कोर हुँदैन।", "यह प्रयास छोड़ दिया जाएगा और स्कोर नहीं होगा।")
add("arcadeQuitConfirm", "Leave", "छोड्नुहोस्", "छोड़ें")
add("arcadeQuitCancel", "Keep playing", "खेल्दै रहनुहोस्", "खेलते रहें")
add("arcadeGameOver", "Run over", "रन समाप्त", "रन समाप्त")
add("arcadeGameOverBody", "A wrong answer ended this run. The server scored it.", "एउटा गलत उत्तरले यो रन अन्त्य गर्‍यो। स्कोर सर्भरले गर्‍यो।", "एक गलत उत्तर ने यह रन समाप्त किया। स्कोर सर्वर ने दिया।")
add("arcadeResultTitle", "Run result", "रनको नतिजा", "रन का परिणाम")
add("arcadeScore", "Score", "स्कोर", "स्कोर")
add("arcadeCorrect", "Correct", "सही", "सही")
add("arcadeWrong", "Wrong", "गलत", "गलत")
add("arcadeSkipped", "Unanswered", "नउत्तरिएको", "अनुत्तरित")
add("arcadeAccuracy", "Accuracy", "शुद्धता", "सटीकता")
add("arcadePlayAgain", "Play again", "फेरि खेल्नुहोस्", "फिर खेलें")
add("arcadeBackToArcade", "Back to arcade", "आर्केडमा फर्कनुहोस्", "आर्केड पर लौटें")
add("arcadeLoadError", "The run could not start.", "रन सुरु हुन सकेन।", "रन शुरू नहीं हो सका।")
add("arcadeEmptyTitle", "No questions for this category yet", "यो श्रेणीमा अझै प्रश्न छैनन्", "इस श्रेणी में अभी प्रश्न नहीं हैं")
add("arcadeEmptyBody", "Try another category, or play with any category.", "अर्को श्रेणी प्रयास गर्नुहोस्, वा कुनै पनि श्रेणीमा खेल्नुहोस्।", "दूसरी श्रेणी आज़माएँ, या किसी भी श्रेणी में खेलें।")
# The server answers 422 with an English sentence when a category has too few
# auto-gradable questions for the mode. Showing that sentence to a Nepali
# reader is an English error in a translated app, so the client says it in the
# user's language instead.
add("arcadeCategoryTooSmall", "This category cannot run this mode yet — not enough questions. Try another category, or play without one.", "यो श्रेणीमा यो मोड चलाउन अझै पर्याप्त प्रश्न छैनन्। अर्को श्रेणी प्रयास गर्नुहोस्, वा श्रेणीबिना खेल्नुहोस्।", "इस श्रेणी में यह मोड अभी नहीं चल सकता — पर्याप्त प्रश्न नहीं हैं। दूसरी श्रेणी आज़माएँ, या बिना श्रेणी खेलें।")
add("arcadeRetry", "Try again", "फेरि प्रयास गर्नुहोस्", "फिर कोशिश करें")

# ── truthful offline/quiz copy (review P0) ────────────────────────────────────
# A failure must never claim that an answer was queued and will be reconciled:
# the write outbox is deliberately unwired. Say only what is true.
add("quizAnswerNotSent", "Your answer could not be sent. Please try again.", "तपाईंको उत्तर पठाउन सकिएन। कृपया फेरि प्रयास गर्नुहोस्।", "आपका उत्तर भेजा नहीं जा सका। कृपया फिर से प्रयास करें।")
add("quizOfflinePracticeUngraded", "Offline practice — this answer is not graded.", "अफलाइन अभ्यास — यो उत्तरको ग्रेड गरिएको छैन।", "ऑफ़लाइन अभ्यास — इस उत्तर का ग्रेड नहीं दिया गया।")
add("quizEmptySession", "This quiz has no questions yet. Please try another.", "यो क्विज़मा अझै प्रश्न छैनन्। कृपया अर्को प्रयास गर्नुहोस्।", "इस क्विज़ में अभी कोई प्रश्न नहीं है। कृपया दूसरा आज़माएँ।")
add("quizIntroScoredAtEnd", "Your score is shown when you finish the quiz.", "क्विज़ सकिएपछि तपाईंको स्कोर देखाइन्छ।", "क्विज़ पूरा होने पर आपका स्कोर दिखाया जाता है।")

# ── onboarding choices (review P1 — every option is localized) ────────────────
add("onbExamLoksewa", "Loksewa / Civil PSC", "लोकसेवा / नागरिक PSC", "लोकसेवा / सिविल PSC")
add("onbExamLoksewaDesc", "Assistant Sub-Engineer, Sub-Engineer, & Engineer exams", "सहायक उप-इन्जिनियर, उप-इन्जिनियर र इन्जिनियर परीक्षा", "सहायक उप-इंजीनियर, उप-इंजीनियर और इंजीनियर परीक्षाएँ")
add("onbExamGate", "GATE / Indian PSC", "GATE / भारतीय PSC", "GATE / भारतीय PSC")
add("onbExamGateDesc", "Graduate Aptitude Test & State Engineering Services", "स्नातक योग्यता परीक्षा र राज्य इन्जिनियरिङ सेवा", "स्नातक योग्यता परीक्षा और राज्य इंजीनियरिंग सेवाएँ")
add("onbExamSsc", "SSC JE / Diploma", "SSC JE / डिप्लोमा", "SSC JE / डिप्लोमा")
add("onbExamSscDesc", "Junior Engineer Technical & General Practice", "जुनियर इन्जिनियर प्राविधिक र सामान्य अभ्यास", "जूनियर इंजीनियर तकनीकी और सामान्य अभ्यास")
add("onbExamUniversity", "University Semester Exams", "विश्वविद्यालय सेमिस्टर परीक्षा", "विश्वविद्यालय सेमिस्टर परीक्षाएँ")
add("onbExamUniversityDesc", "Structural, Geotechnical, Surveying, & Fluid Mechanics", "संरचना, भू-प्राविधिक, सर्वेक्षण र तरल यान्त्रिकी", "संरचना, भू-तकनीकी, सर्वेक्षण और तरल यांत्रिकी")
add("onbGoalCasual", "Casual Review", "सामान्य समीक्षा", "सामान्य समीक्षा")
add("onbGoalCasualDesc", "10-15 daily questions to maintain streak", "स्ट्रिक कायम राख्न दिनमा १०–१५ प्रश्न", "स्ट्रीक बनाए रखने के लिए दिन में 10–15 प्रश्न")
add("onbGoalFocused", "Focused Mastery", "केन्द्रित निपुणता", "केंद्रित निपुणता")
add("onbGoalFocusedDesc", "25-30 questions + formula revisions", "२५–३० प्रश्न र सूत्र पुनरावलोकन", "25–30 प्रश्न + सूत्र पुनरावलोकन")
add("onbGoalIntensive", "Intensive Sprint", "तीव्र अभ्यास", "तीव्र स्प्रिंट")
add("onbGoalIntensiveDesc", "Mock exam practice & comprehensive tests", "मक परीक्षा अभ्यास र व्यापक परीक्षा", "मॉक परीक्षा अभ्यास और व्यापक परीक्षाएँ")
add("onbLevelStudent", "Engineering Student", "इन्जिनियरिङ विद्यार्थी", "इंजीनियरिंग छात्र")
add("onbLevelStudentDesc", "Currently enrolled in Civil Engineering diploma/degree", "हाल नागरिक इन्जिनियरिङ डिप्लोमा/डिग्रीमा अध्ययनरत", "वर्तमान में सिविल इंजीनियरिंग डिप्लोमा/डिग्री में नामांकित")
add("onbLevelGraduate", "Graduate / Job Seeker", "स्नातक / रोजगारी खोजी", "स्नातक / नौकरी चाहने वाले")
add("onbLevelGraduateDesc", "Actively preparing for competitive technical exams", "प्रतिस्पर्धी प्राविधिक परीक्षाको तयारीमा", "प्रतिस्पर्धी तकनीकी परीक्षाओं की तैयारी में")
add("onbLevelEngineer", "Practicing Engineer", "अभ्यासरत इन्जिनियर", "व्यावसायिक इंजीनियर")
add("onbLevelEngineerDesc", "Refreshing core theory and design standards", "मूल सिद्धान्त र डिजाइन मापदण्ड पुनरावलोकन", "मूल सिद्धांत और डिज़ाइन मानकों का पुनरावलोकन")
# The server publishes `casual`/`serious`/`beast` as goal intensities. `casual`
# reuses onbGoalCasual; these two are the missing localized labels. The server's
# English `label` is never rendered.
add("onbGoalSerious", "Serious Prep", "गम्भीर तयारी", "गंभीर तैयारी")
add("onbGoalBeast", "Beast Mode", "अति तीव्र अभ्यास", "अति तीव्र अभ्यास")

# ── remaining surfaces (review P1/P2) ─────────────────────────────────────────
add("authPasswordUpdatedNotice", "Password updated. Sign in with your new password.", "पासवर्ड अपडेट भयो। नयाँ पासवर्डले साइन इन गर्नुहोस्।", "पासवर्ड अपडेट हो गया। नए पासवर्ड से साइन इन करें।")
add("notifToday", "Today", "आज", "आज")
add("notifYesterday", "Yesterday", "हिजो", "कल")
add("notifDaysAgo", "{count} days ago", "{count} दिन अघि", "{count} दिन पहले", ["count"])
add("tutorPromptExample1", "Explain soil compaction in simple terms", "माटोको कम्प्याक्शन सरल शब्दमा व्याख्या गर्नुहोस्", "मिट्टी के कॉम्पैक्शन को सरल शब्दों में समझाएँ")
add("tutorPromptExample2", "Help me plan this week's study", "यो हप्ताको अध्ययन योजना बनाउन मद्दत गर्नुहोस्", "इस सप्ताह की पढ़ाई की योजना बनाने में मदद करें")
add("walletUpdated", "Updated", "अपडेट गरिएको", "अपडेट किया गया")
add("battleMatchStartingIn", "Match found — starting in {seconds}s", "प्रतियोगी भेटियो — {seconds} सेकेन्डमा सुरु", "प्रतियोगी मिल गया — {seconds} सेकंड में शुरू", ["seconds"])

# ── review P2: validator copy, share subject, wallet, funnel, syllabus ───────
add("authEnterPassword", "Please enter your password", "कृपया आफ्नो पासवर्ड लेख्नुहोस्", "कृपया अपना पासवर्ड दर्ज करें")
add("authEnterName", "Please enter your name", "कृपया आफ्नो नाम लेख्नुहोस्", "कृपया अपना नाम दर्ज करें")
add("walletUpdatedAt", "Updated {date}", "{date} अपडेट गरिएको", "{date} अपडेट किया गया", ["date"])
add("quizShareSubject", "My LoveMCQ Result — {title}", "मेरो LoveMCQ नतिजा — {title}", "मेरा LoveMCQ परिणाम — {title}", ["title"])
add("quizFunnelCategories", "Categories", "श्रेणीहरू", "श्रेणियाँ")
add("quizFunnelTopics", "Topics", "विषयहरू", "विषय")
add(
    "syllabusVersionsLoadFailed",
    "Could not load syllabus versions.",
    "पाठ्यक्रम संस्करणहरू लोड गर्न सकिएन।",
    "पाठ्यक्रम संस्करण लोड नहीं हो सके।",
)
add(
    "syllabusTreeLoadFailed",
    "Could not load the syllabus.",
    "पाठ्यक्रम लोड गर्न सकिएन।",
    "पाठ्यक्रम लोड नहीं हो सका।",
)

# ── copy the coverage scanner found hardcoded in screens ─────────────────────
add("gameClaimMissionFailed", "Could not claim this mission", "यो मिसन दावी गर्न सकिएन", "यह मिशन दावा नहीं हो सका")
add("quizFeedbackGreatJob", "Great job!", "शानदार काम!", "बढ़िया काम!")
add("quizFeedbackNotQuite", "Not quite", "पूरा सही होइन", "पूरी तरह सही नहीं")
add("commonSuccess", "Success", "सफल", "सफल")
add("commonFailed", "Failed", "असफल", "विफल")
add("storeEquipAction", "Equip", "लगाउनुहोस्", "लगाएं")
add("storePreviewAction", "Preview", "झलक हेर्नुहोस्", "झलक देखें")
add("streakFreezeFailed", "Freeze failed — check coins or donor badge.", "फ्रिज असफल भयो — क्विन वा दाता ब्याज जाँच्नुहोस्।", "फ्रीज़ विफल — कॉइन या दाता बैज जांचें।")

# ── accessibility: icon-only control labels ──────────────────────────────────
# Every icon-only IconButton in features/**/presentation gets a localized
# tooltip. Where no existing key described the action, it is added here.
add("a11yShowPassword", "Show password", "पासवर्ड देखाउनुहोस्", "पासवर्ड दिखाएं")
add("a11yHidePassword", "Hide password", "पासवर्ड लुकाउनुहोस्", "पासवर्ड छिपाएं")
add("a11yRemoveField", "Remove field", "फाँट हटाउनुहोस्", "फ़ील्ड हटाएं")
add("a11yRemoveBookmark", "Remove bookmark", "बुकमार्क हटाउनुहोस्", "बुकमार्क हटाएं")
add("a11yRateStar", "Rate {count} stars", "{count} तारे दिनुहोस्", "{count} सितारे दें", ["count"])
add("a11yMarkComplete", "Mark as complete", "पूरा भएको जनाउनुहोस्", "पूरे के रूप में चिह्नित करें")
add("a11ySend", "Send", "पठाउनुहोस्", "भेजें")

# ── learner reads: feed, hall of fame, analytics, review ────────────────────
# The copy these screens need is more specific than the nearest existing key.
add("feedActivityFeed", "Activity feed", "गतिविधि फिड", "गतिविधि फ़ीड")
add("feedPersonalized", "Personalized", "व्यक्तिगत", "व्यक्तिगत")
add("feedNoActivityYet", "No activity yet", "अहिलेसम्म कुनै गतिविधि छैन", "अभी तक कोई गतिविधि नहीं")
add("hallOfFameTitle", "Hall of Fame", "प्रसिद्धि कक्ष", "प्रसिद्धि कक्ष")
add("hallOfFameAllRecords", "All records", "सबै रेकर्ड", "सभी रिकॉर्ड")
add("hallOfFameNoRecords", "No records yet", "अहिलेसम्म कुनै रेकर्ड छैन", "अभी तक कोई रिकॉर्ड नहीं")
add("hallOfFameSearchRecords", "Search records", "रेकर्ड खोज्नुहोस्", "रिकॉर्ड खोजें")
add("analyticsYourProgress", "Your progress", "तपाईंको प्रगति", "आपकी प्रगति")
add("analyticsTotalAttempts", "Total attempts", "जम्मा प्रयास", "कुल प्रयास")
add("analyticsQuestionsAnswered", "Questions answered", "उत्तर दिएका प्रश्न", "उत्तर दिए गए प्रश्न")
add("analyticsCorrectAnswers", "Correct answers", "सही उत्तर", "सही उत्तर")
add("reviewAnswersLocked", "Answers are locked until results are released.", "नतिजा जारी नभएसम्म उत्तरहरू लक रहन्छन्।", "परिणाम जारी होने तक उत्तर बंद रहते हैं।")

# ── batch 2: past papers, word bank, resource hub, profiles, social, rewards ──
# The batch-2 screens reuse broad keys today; each of these names its surface.
add("pastPapersTitle", "Past papers", "पुराना प्रश्नपत्र", "पुराने प्रश्नपत्र")
add("pastPapersEmpty", "No past papers found", "कुनै पुराना प्रश्नपत्र भेटिएन", "कोई पुराना प्रश्नपत्र नहीं मिला")
add("pastPaperDetailTitle", "Past paper", "प्रश्नपत्र", "प्रश्नपत्र")
add("pastPaperScans", "Scanned pages", "स्क्यान गरिएका पृष्ठ", "स्कैन किए गए पृष्ठ")
add("pastPaperQuestions", "Questions", "प्रश्नहरू", "प्रश्न")
add("wordBankTitle", "Word bank", "शब्द भण्डार", "शब्द भंडार")
add("wordBankEmpty", "No words found", "कुनै शब्द भेटिएन", "कोई शब्द नहीं मिला")
add("resourceHubTitle", "Resource hub", "स्रोत केन्द्र", "संसाधन केंद्र")
add("resourceSectionTopRated", "Top rated", "उत्कृष्ट मूल्याङ्कन", "सर्वश्रेष्ठ रेटेड")
add("resourceSectionRecentlyAdded", "Recently added", "हालै थपिएको", "हाल ही में जोड़ा गया")
add("publicProfileTitle", "Public profile", "सार्वजनिक प्रोफाइल", "सार्वजनिक प्रोफ़ाइल")
add("compareProfiles", "Compare profiles", "प्रोफाइल तुलना गर्नुहोस्", "प्रोफ़ाइल की तुलना करें")
add("profileComparisonTitle", "Profile comparison", "प्रोफाइल तुलना", "प्रोफ़ाइल तुलना")
add("impactLeadersTitle", "Impact leaders", "प्रभाव नेता", "प्रभाव नेता")
add("impactLeaderQualifiedReferrals", "Qualified referrals", "योग्य रेफरल", "योग्य रेफ़रल")
add("rewardCenterTitle", "Reward center", "पुरस्कार केन्द्र", "पुरस्कार केंद्र")
add("rewardCenterPrizes", "Available prizes", "उपलब्ध पुरस्कार", "उपलब्ध पुरस्कार")

# ── home explore grid (compact, localized) ─────────────────────────────────
add("homeExplorePracticeTitle", "Practice MCQs", "अभ्यास प्रश्न", "अभ्यास प्रश्न")
add("homeExplorePracticeSub", "Loksewa & Topic Sets", "लोकसेवा र विषय सेट", "लोकसेवा और विषय सेट")
add("homeExploreCalcSub", "Civil Formula Engines", "सिविल सूत्र इन्जिन", "सिविल सूत्र इंजन")
add("homeExploreBattleSub", "Realtime 1v1 PvP", "वास्तविक समय 1v1", "रियल टाइम 1v1")
add("homeExploreWorldsSub", "Chapters, Stars & Bosses", "अध्याय, स्टार र बड", "अध्याय, सितारे और बॉस")
add("homeExploreStreakTitle", "Streak", "स्ट्रिक", "स्ट्रीक")
add("homeExploreStreakSub", "Repair, Insurance & Wager", "मर्मत, बीमा र वागर", "मरम्मत, बीमा और वेजर")
add("homeExploreCoursesSub", "Full Syllabus Tracks", "पूर्ण पाठ्यक्रम ट्र्याक", "पूर्ण पाठ्यक्रम ट्रैक")

# ── notification reminder settings ──────────────────────────────────────────
add("settingsNotificationsSection", "Notifications", "सूचनाहरू", "सूचनाएँ")
add("notificationReminderTime", "Daily reminder time", "दैनिक सम्झना समय", "दैनिक अनुस्मारक समय")
add("notificationTimeZone", "Time zone", "समय क्षेत्र", "समय क्षेत्र")
add("notificationEmail", "Email", "इमेल", "ईमेल")
add("notificationTelegram", "Telegram", "टेलिग्राम", "टेलीग्राम")
add("notificationWhatsapp", "WhatsApp", "व्हाट्सएप", "व्हाट्सएप")
add("notificationReminderHint", "Reminders arrive at this time in your local time zone. Quiet hours still apply.", "सम्झनाहरू तपाईंको स्थानीय समय क्षेत्रको यो समयमा आउँछन्। शान्त समय अझै लागू हुन्छ।", "अनुस्मारक आपके स्थानीय समय क्षेत्र के इस समय पर आते हैं। शांत घंटे अभी भी लागू हैं।")
add("notificationSave", "Save reminder settings", "सम्झना सेटिङ सुरक्षित गर्नुहोस्", "अनुस्मारक सेटिंग सहेजें")
add("notificationSaved", "Reminder settings saved", "सम्झना सेटिङ सुरक्षित भयो", "अनुस्मारक सेटिंग सहेजी गई")
add("notificationSaveFailed", "Saved on this device; server sync failed", "यो यन्त्रमा सुरक्षित भयो; सर्भर सिङ्क असफल भयो", "इस डिवाइस पर सहेजा गया; सर्वर सिंक विफल")

# ── write ────────────────────────────────────────────────────────────────────
# The placeholder types decide the signature gen-l10n generates.
#
# `Object` accepts whatever the caller has — an int, a double, a String, an
# enum's `name` — and gen-l10n stringifies it. A narrower type (`int`,
# `String`) makes the *client* the place where a mismatch is found, and the
# mismatch is a compile error in a screen that was correct the moment the
# server changed a field from a count to a label.
#
# The one thing `Object` does not accept is `null`, so a nullable value has
# to be coalesced at the call site. That is the right place for it: the
# screen knows what to show when the server sent nothing.
PLACEHOLDER_TYPES = {}


# ── transliteration consistency ──────────────────────────────────────────────
# A term that is transliterated has one spelling per locale. The Nepali
# transliteration of "quiz" is क्विज and the Hindi one carries the nukta,
# क्विज़; without this, a message added in a hurry ends up with the other
# spelling and the app reads as machine-made.
NORMALISE = {
    # The patterns are regexes: the Hindi rule adds a nukta, and `क्विज` is a
    # prefix of `क्विज़`, so it has to look ahead to avoid a second one.
    "ne": {
        r"क्विज़": "क्विज",
    },
    "hi": {
        "क्विज(?!़)": "क्विज़",
    },
}


def normalise(value, locale):
    """One spelling per term, per locale."""
    for pattern, right in NORMALISE.get(locale, {}).items():
        value = re.sub(pattern, right, value)
    return value


def build(locale_index, locale):
    out = {"@@locale": locale}
    for key, values in T.items():
        out[key] = normalise(values[locale_index], locale)
        names = values[3]
        if names:
            meta = {"placeholders": {}}
            for name in names:
                meta["placeholders"][name] = {
                    "type": PLACEHOLDER_TYPES.get(name, "Object")
                }
            out["@" + key] = meta
    return out


def write(locale_index, locale):
    data = build(locale_index, locale)
    path = os.path.join(L10N, "app_%s.arb" % locale)
    with io.open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(json.dumps(data, ensure_ascii=False, indent=2))
        fh.write("\n")
    print("wrote %s (%d keys)" % (os.path.relpath(path, BASE), len(data) - 1))


add("eiceReadinessTitle", "Readiness check", "तयारी जाँच", "तैयारी जाँच")
add("eiceReadinessReady", "Ready", "तयार", "तैयार")
add("eiceReadinessNotReady", "Not ready", "तयार छैन", "तैयार नहीं")
add("eiceReadinessInsufficient", "Need more evidence", "थप प्रमाण आवश्यक", "अधिक प्रमाण आवश्यक")
add("eiceReadinessQuestions", "Questions", "प्रश्नहरू", "प्रश्न")
add("eiceReadinessRemaining", "Still needed", "अझै आवश्यक", "अभी भी आवश्यक")
add("eiceReadinessMetrics", "{accuracy}% · BKT {bkt} · CI ±{ci}", "{accuracy}% · BKT {bkt} · CI ±{ci}", "{accuracy}% · BKT {bkt} · CI ±{ci}", ["accuracy", "bkt", "ci"])

# ── Beta coaching, EICE planner, syllabus tree, analytics & AI doubt sheets ──
add("commonStarting", "Starting...", "सुरु हुँदैछ...", "शुरू हो रहा है...")
add("commonStart", "Start", "सुरु गर्नुहोस्", "शुरू करें")
add("eiceAskAiCoach", "Ask AI Coach", "AI कोचलाई सोध्नुहोस्", "AI कोच से पूछें")
add("eiceAddExamGoal", "Add Exam Goal", "परीक्षा लक्ष्य थप्नुहोस्", "परीक्षा लक्ष्य जोड़ें")
add("eiceNewExamGoal", "New Exam Goal", "नयाँ परीक्षा लक्ष्य", "नया परीक्षा लक्ष्य")
add("eicePlanViaAiCoach", "Plan via AI Coach", "AI कोचबाट योजना बनाउनुहोस्", "AI कोच से योजना बनाएं")
add("eiceBetaActiveBanner", "Free Beta Access active — full AI coaching, verification & multi-course tools unlocked.", "निःशुल्क बीटा पहुँच सक्रिय छ — पूर्ण AI कोचिङ, प्रमाणीकरण र बहु-कोर्स सुविधा खुला छन्।", "निःशुल्क बीटा एक्सेस सक्रिय है — पूर्ण AI कोचिंग, सत्यापन और बहु-कोर्स सुविधाएं अनलॉक हैं।")
add("eiceCompetitionTarget", "Competition Target & Training Load", "प्रतिस्पर्धा लक्ष्य र अभ्यास भार", "प्रतिस्पर्धा लक्ष्य और अभ्यास भार")
add("eiceCompetitionSummary", "Posts: {posts} · Applicants: {applicants} · Target Accuracy: {accuracy}%", "पद: {posts} · आवेदक: {applicants} · लक्ष्य शुद्धता: {accuracy}%", "पद: {posts} · आवेदक: {applicants} · लक्ष्य सटीकता: {accuracy}%", ["posts", "applicants", "accuracy"])
add("eiceMultiCourseSplit", "Multi-Course Daily Split", "बहु-कोर्स दैनिक बाँडफाँड", "बहु-कोर्स दैनिक विभाजन")
add("eiceTrackBudgetChip", "{track}: {questions} Qs · {minutes}m", "{track}: {questions} प्रश्न · {minutes} मि.", "{track}: {questions} प्रश्न · {minutes} मि.", ["track", "questions", "minutes"])
add("eiceScientificWindows", "Scientific Study Windows (Local Time)", "वैज्ञानिक अध्ययन समय (स्थानीय समय)", "वैज्ञानिक अध्ययन समय (स्थानीय समय)")
add("eiceStudyWindowRow", "{window} · {label} ({minutes}m · {questions} Qs)", "{window} · {label} ({minutes} मि. · {questions} प्रश्न)", "{window} · {label} ({minutes} मि. · {questions} प्रश्न)", ["window", "label", "minutes", "questions"])
add("eiceTeacherAuditGap", "Teacher Audit: Claim vs Proof Gap {gap}%", "शिक्षक जाँच: दाबी र प्रमाण बीच {gap}% अन्तर", "शिक्षक जांच: दावा और प्रमाण में {gap}% अंतर", ["gap"])
add("eiceDailyContractTitle", "Daily Contract & Claim Verification", "दैनिक वाचा र दाबी प्रमाणीकरण", "दैनिक अनुबंध और दावा सत्यापन")
add("eiceCommitmentSummary", "{date} · Due {due} · {done}/{total} Qs ({status})", "{date} · समय {due} · {done}/{total} प्रश्न ({status})", "{date} · समय {due} · {done}/{total} प्रश्न ({status})", ["date", "due", "done", "total", "status"])
add("eiceVerifyClaimQuiz", "Verify Claim Quiz", "दाबी जाँच क्विज", "दावा जांच क्विज़")
add("eiceLockTodayTarget", "Lock Today's Target", "आजको लक्ष्य लक गर्नुहोस्", "आज का लक्ष्य लॉक करें")
add("eiceContractLockedSnack", "Today's local study contract locked!", "आजको स्थानीय अध्ययन वाचा लक गरियो!", "आज का स्थानीय अध्ययन अनुबंध लॉक हो गया!")
add("eiceDefaultGoalName", "Civil Engineering Goal", "सिभिल इन्जिनियरिङ लक्ष्य", "सिविल इंजीनियरिंग लक्ष्य")
add("eiceGoalSheetTitle", "Set Exam Goal & Work Routine", "परीक्षा लक्ष्य र कार्य तालिका सेट गर्नुहोस्", "परीक्षा लक्ष्य और कार्य दिनचर्या सेट करें")
add("eiceEditGoalSheetTitle", "Edit Exam Goal & Schedule", "परीक्षा लक्ष्य र तालिका सम्पादन गर्नुहोस्", "परीक्षा लक्ष्य और शेड्यूल संपादित करें")
add("eiceEditGoalTooltip", "Edit Goal", "लक्ष्य सम्पादन", "लक्ष्य संपादित करें")
add("eiceDeleteGoalTooltip", "Delete Goal", "लक्ष्य हटाउनुहोस्", "लक्ष्य हटाएं")
add("eiceDeleteGoalTitle", "Remove exam goal?", "परीक्षा लक्ष्य हटाउने?", "परीक्षा लक्ष्य हटाएं?")
add("eiceDeleteGoalMessage", "Remove {name} from your active study planner?", "{name} लाई सक्रिय अध्ययन योजनाबाट हटाउने?", "क्या {name} को अपने सक्रिय अध्ययन प्लानर से हटाएं?", ["name"])
add("eiceDeleteGoalConfirm", "Remove", "हटाउनुहोस्", "हटाएं")
add("eiceGoalDeletedSnack", "Exam goal removed.", "परीक्षा लक्ष्य हटाइयो।", "परीक्षा लक्ष्य हटाया गया।")
add("eiceCourseTrackLabel", "Course / Track", "कोर्स / ट्र्याक", "कोर्स / ट्रैक")
add("eiceTargetExamNameLabel", "Target Exam Name", "लक्ष्य परीक्षा नाम", "लक्ष्य परीक्षा नाम")
add("eiceExamDateLabel", "Exam Date (YYYY-MM-DD)", "परीक्षा मिति (वर्ष-महिना-दिन)", "परीक्षा तिथि (वर्ष-महीना-दिन)")
add("eiceDailyMinutesLabel", "Daily Minutes", "दैनिक मिनेट", "दैनिक मिनट")
add("eiceDailyQuestionsLabel", "Daily Qs", "दैनिक प्रश्न", "दैनिक प्रश्न")
add("eiceVacantPostsLabel", "Vacant Posts (e.g. 50)", "रिक्त पद (जस्तै 50)", "रिक्त पद (जैसे 50)")
add("eiceApplicantsLabel", "Applicants (e.g. 10000)", "आवेदक (जस्तै 10000)", "आवेदक (जैसे 10000)")
add("eiceRoutineLabel", "Job / Study Routine", "काम / अध्ययन दिनचर्या", "नौकरी / अध्ययन दिनचर्या")
add("eiceRoutineStudent", "Full-time Student", "पूर्णकालीन विद्यार्थी", "पूर्णकालिक छात्र")
add("eiceRoutineWorking", "Working Professional", "कामकाजी पेशेवर", "कार्यरत पेशेवर")
add("eiceJobStartLabel", "Job Start (HH:MM)", "काम सुरु (घण्टा:मिनेट)", "काम शुरू (घंटा:मिनट)")
add("eiceJobEndLabel", "Job End (HH:MM)", "काम समाप्त (घण्टा:मिनेट)", "काम समाप्त (घंटा:मिनट)")
add("eicePeakFocusLabel", "Peak Biological Focus", "उच्च एकाग्रता समय", "उच्च एकाग्रता समय")
add("eicePeakMorning", "Early Bird (Morning Peak)", "बिहानी (प्रभातकाल उच्च)", "सुबह (प्रातःकालीन पीक)")
add("eicePeakNight", "Night Owl (Late Peak)", "रात्रिकाल (साँझ/रात उच्च)", "रात्रि (देर शाम/रात पीक)")
add("eiceSavingGoal", "Saving Goal...", "लक्ष्य सुरक्षित हुँदैछ...", "लक्ष्य सहेजा जा रहा है...")
add("eiceSaveAndBuildSchedule", "Save Goal & Build Schedule", "लक्ष्य सुरक्षित गरी तालिका बनाउनुहोस्", "लक्ष्य सहेजें और शेड्यूल बनाएं")
add("eiceUpdateGoalButton", "Update Goal & Rebuild Plan", "लक्ष्य अद्यावधिक गरी योजना बनाउनुहोस्", "लक्ष्य अपडेट करें और प्लान बनाएं")
add("eiceCommitSheetTitle", "Lock Today's Study Target", "आजको अध्ययन लक्ष्य लक गर्नुहोस्", "आज का अध्ययन लक्ष्य लॉक करें")
add("eiceTargetTimeLabel", "Target Cutoff Time (HH:MM)", "लक्ष्य समय सीमा (घण्टा:मिनेट)", "लक्ष्य समय सीमा (घंटा:मिनट)")
add("eiceTargetTimeInvalid", "Enter a valid 24-hour time (HH:MM)", "मान्य २४-घण्टे समय लेख्नुहोस्", "मान्य 24-घंटे समय दर्ज करें")
add("homeGreetingFallback", "Learner", "विद्यार्थी", "विद्यार्थी")
add("countdownDays", "DAYS", "दिन", "दिन")
add("countdownHours", "HRS", "घण्टा", "घंटे")
add("countdownMinutes", "MIN", "मिनेट", "मिनट")
add("countdownSeconds", "SEC", "सेकेन्ड", "सेकंड")
add("eiceRequiredQuestionsLabel", "Required Questions", "आवश्यक प्रश्न", "आवश्यक प्रश्न")
add("eiceRequiredMinutesLabel", "Required Minutes", "आवश्यक मिनेट", "आवश्यक मिनट")
add("flipClockTimezoneBadge", "LOCAL · {tz}", "स्थानीय · {tz}", "स्थानीय · {tz}", ["tz"])

add("analyticsStartDrillError", "Could not start targeted drill: {error}", "लक्षित अभ्यास सुरु गर्न सकिएन: {error}", "लक्षित अभ्यास शुरू नहीं हो सका: {error}", ["error"])
add("analyticsBetaActiveBanner", "Free Beta Mode Active — targeted question-type & verification drills are unlocked for beta testing.", "निःशुल्क बीटा मोड सक्रिय छ — प्रश्न-प्रकार र प्रमाणीकरण अभ्यास खुला छन्।", "निःशुल्क बीटा मोड सक्रिय है — प्रश्न-प्रकार और सत्यापन अभ्यास अनलॉक हैं।")
add("analyticsClaimVsProofTitle", "Claim vs Proof Audit", "दाबी र प्रमाण जाँच", "दावा बनाम प्रमाण जांच")
add("analyticsClaimVsProofSummary", "Claimed: {claimed}% · Verified: {verified}% · Gap: {gap}%", "दाबी: {claimed}% · प्रमाणित: {verified}% · अन्तर: {gap}%", "दावा: {claimed}% · सत्यापित: {verified}% · अंतर: {gap}%", ["claimed", "verified", "gap"])
add("analyticsVerifyClaimedTopics", "Verify Claimed Topics", "दाबी गरिएका विषय जाँच्नुहोस्", "दावा किए गए विषय जांचें")
add("analyticsQuestionFormatsTitle", "Strong & Weak Question Formats", "बलियो र कमजोर प्रश्न ढाँचा", "मजबूत और कमजोर प्रश्न प्रारूप")
add("analyticsFormatStats", "{correct}/{total} correct · {band}{avgTime}", "{correct}/{total} सही · {band}{avgTime}", "{correct}/{total} सही · {band}{avgTime}", ["correct", "total", "band", "avgTime"])
add("analyticsDrillCta", "{accuracy}% · 10Q", "{accuracy}% · 10 प्रश्न", "{accuracy}% · 10 प्रश्न", ["accuracy"])
add("analyticsAskCoachWeaknesses", "Ask AI Coach About Weaknesses", "कमजोरी बारे AI कोचलाई सोध्नुहोस्", "कमजोरियों के बारे में AI कोच से पूछें")

add("coursesEnrollError", "Could not update enrollment: {error}", "नामांकन अद्यावधिक गर्न सकिएन: {error}", "नामांकन अपडेट नहीं हो सका: {error}", ["error"])
add("coursesTabAll", "All ({count})", "सबै ({count})", "सभी ({count})", ["count"])
add("coursesTabEnrolled", "Enrolled ({count})", "भर्ना भएका ({count})", "नामांकित ({count})", ["count"])
add("coursesCardMeta", "{questions} Qs · {meta}", "{questions} प्रश्न · {meta}", "{questions} प्रश्न · {meta}", ["questions", "meta"])
add("coursesMetaTocNodes", "{count} TOC nodes", "{count} विषय खण्ड", "{count} विषय नोड्स", ["count"])
add("coursesMetaChapters", "{count} chapters", "{count} अध्याय", "{count} अध्याय", ["count"])
add("coursesEnrolledBadge", "Enrolled ✓", "भर्ना भयो ✓", "नामांकित ✓")
add("coursesEnrollButton", "+ Enroll", "+ भर्ना हुनुहोस्", "+ नामांकन करें")
add("coursesBookIndexTooltip", "Book-Index Syllabus", "पुस्तक-सूची पाठ्यक्रम", "पुस्तक-सूची पाठ्यक्रम")

add("syllabusStartQuizError", "Could not start {scope} quiz: {error}", "{scope} क्विज सुरु गर्न सकिएन: {error}", "{scope} क्विज़ शुरू नहीं हो सका: {error}", ["scope", "error"])
add("syllabusMicro10Qs", "Micro 10 Qs", "माइक्रो १० प्रश्न", "माइक्रो 10 प्रश्न")
add("syllabusChapterTest", "Chapter Test", "अध्याय परीक्षा", "अध्याय परीक्षण")
add("syllabusVerifyClaim", "Verify Claim", "दाबी जाँच्नुहोस्", "दावा जांचें")

add("doubtDefaultReply", "Here is a breakdown of this concept.", "यस अवधारणाको विस्तृत व्याख्या यहाँ छ।", "इस अवधारणा का विवरण यहाँ है।")
add("doubtSheetTitle", "AI Doubt & Mistake Coach", "AI शंका र गल्ती कोच", "AI संदेह और त्रुटि कोच")
add("doubtSheetSubtitle", "Understands your mistake, weak question formats & claims", "तपाईंको गल्ती, कमजोर प्रश्न र दाबी बुझ्छ", "आपकी गलती, कमजोर प्रश्न और दावे समझता है")
add("doubtInputHint", "Ask why or ask for a practice set...", "किन भयो वा अभ्यास सेट सोध्नुहोस्...", "कारण पूछें या अभ्यास सेट मांगें...")

add("tutorChipEngGoal", "Set 3-mo Engineering goal (50 posts)", "३ महिने इन्जिनियरिङ लक्ष्य (५० पद)", "3 माह इंजीनियरिंग लक्ष्य (50 पद)")
add("tutorChipVerifyClaim", "Verify my claimed syllabus progress", "मेरो दाबी गरिएको प्रगति जाँच्नुहोस्", "मेरी दावा की गई प्रगति जांचें")
add("tutorActionPlanner", "Planner", "योजनाकार", "प्लानर")

add("quizAskAiDeepen", "Ask AI to Deepen Concept", "अवधारणा बुझ्न AI सोध्नुहोस्", "अवधारणा गहराई से समझने के लिए AI से पूछें")
add("quizAskAiMistake", "Ask AI Doubt on Mistake", "गल्ती बारे AI लाई सोध्नुहोस्", "गलती पर AI से संदेह पूछें")
add("quizAskAiDoubt", "Ask AI Doubt", "AI लाई शंका सोध्नुहोस्", "AI से संदेह पूछें")
add("quizAskAi", "Ask AI", "AI सोध्नुहोस्", "AI से पूछें")
add("practiceAskAiCompanion", "Stuck? Ask AI Doubt Companion", "अड्किनुभयो? AI शंका साथीलाई सोध्नुहोस्", "अटक गए? AI संदेह साथी से पूछें")
add("quizAskAiWhyMissed", "Ask AI Why I Missed This", "किन गल्ती भयो AI लाई सोध्नुहोस्", "AI से पूछें कि यह क्यों गलत हुआ")

validate()

write(0, "en")
write(1, "ne")
write(2, "hi")
print("master table: %d keys" % len(T))
