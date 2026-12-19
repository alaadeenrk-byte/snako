import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class AppLocaleSettings {
  static const supportedLocales = [Locale('ar'), Locale('en')];
  static const _preferenceKey = 'app_language';

  static final ValueNotifier<Locale> locale = ValueNotifier(const Locale('ar'));
  static bool needsSelection = false;

  static const localizationsDelegates = [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  static Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final savedLanguage = preferences.getString(_preferenceKey);
    if (savedLanguage == 'ar' || savedLanguage == 'en') {
      locale.value = Locale(savedLanguage == 'ar' ? 'ar' : 'en');
      needsSelection = false;
      return;
    }

    final systemLanguage =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    if (systemLanguage == 'ar' || systemLanguage == 'en') {
      locale.value = Locale(systemLanguage);
      needsSelection = false;
      return;
    }

    locale.value = const Locale('ar');
    needsSelection = true;
  }

  static Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'ar' && languageCode != 'en') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_preferenceKey, languageCode);
    if (!saved) {
      throw StateError('Could not save the selected app language.');
    }
    locale.value = Locale(languageCode);
    needsSelection = false;
  }
}

abstract final class AppStrings {
  static const _arabic = <String, String>{
    'Choose your language': 'اختر لغتك',
    'Select the language you want to use in the app.':
        'اختر اللغة التي تريد استخدامها في التطبيق.',
    'Arabic': 'العربية',
    'English': 'الإنجليزية',
    'Language': 'اللغة',
    'Could not save language preference: {error}':
        'تعذر حفظ إعداد اللغة: {error}',
    'Welcome Back': 'مرحبًا بعودتك',
    'Sign in to continue': 'سجّل الدخول للمتابعة',
    'Sign in to start delivering': 'سجّل الدخول لبدء التوصيل',
    'Sign in to manage your restaurant or store':
        'سجّل الدخول لإدارة مطعمك أو متجرك',
    'Password': 'كلمة المرور',
    'Use the email you registered with':
        'استخدم البريد الإلكتروني الذي سجلت به',
    'Forgot Password?': 'هل نسيت كلمة المرور؟',
    'Sign In': 'تسجيل الدخول',
    'Sign Up': 'إنشاء حساب',
    "Don't have an account? ": 'ليس لديك حساب؟ ',
    'Continue with Google': 'المتابعة باستخدام Google',
    'or': 'أو',
    'Home': 'الرئيسية',
    'Restaurants': 'المطاعم',
    'Cart': 'السلة',
    'Dashboard': 'لوحة التحكم',
    'My Orders': 'طلباتي',
    'Menu': 'القائمة',
    'Orders': 'الطلبات',
    'Restaurant Dashboard': 'لوحة تحكم المطعم',
    'Driver Dashboard': 'لوحة تحكم السائق',
    'Profile': 'الملف الشخصي',
    'User not found': 'لم يتم العثور على المستخدم',
    'Loading profile...': 'جارٍ تحميل الملف الشخصي...',
    'Loading...': 'جارٍ التحميل...',
    'Loading restaurants...': 'جارٍ تحميل المطاعم...',
    'Loading driver data...': 'جارٍ تحميل بيانات السائق...',
    'Loading earnings...': 'جارٍ تحميل الأرباح...',
    'Loading orders...': 'جارٍ تحميل الطلبات...',
    'Loading restaurant status...': 'جارٍ تحميل حالة المطعم...',
    'Loading restaurant data...': 'جارٍ تحميل بيانات المطعم...',
    'Redirecting to setup...': 'جارٍ التوجيه إلى الإعداد...',
    'Loading menu items...': 'جارٍ تحميل عناصر القائمة...',
    'Loading addresses...': 'جارٍ تحميل العناوين...',
    'Loading payment methods...': 'جارٍ تحميل طرق الدفع...',
    'Loading order history...': 'جارٍ تحميل سجل الطلبات...',
    'Loading restaurant...': 'جارٍ تحميل المطعم...',
    'Loading notification preferences...': 'جارٍ تحميل تفضيلات الإشعارات...',
    'Loading your orders...': 'جارٍ تحميل طلباتك...',
    'Oops! Something went wrong': 'عذرًا! حدث خطأ ما',
    'Try Again': 'حاول مرة أخرى',
    'Complete Your Profile': 'أكمل ملفك الشخصي',
    'Almost done': 'أوشكت على الانتهاء',
    'Create Your Account': 'أنشئ حسابك',
    'Join us and start ordering delicious food':
        'انضم إلينا وابدأ بطلب أشهى الوجبات',
    'Driver Registration': 'تسجيل السائق',
    'Become a Driver': 'انضم إلى السائقين',
    'Join our delivery team and start earning':
        'انضم إلى فريق التوصيل وابدأ بتحقيق الأرباح',
    'Personal Information': 'المعلومات الشخصية',
    'Vehicle Information': 'معلومات المركبة',
    'Please enter vehicle type': 'يرجى إدخال نوع المركبة',
    'Please enter license number': 'يرجى إدخال رقم الرخصة',
    'Restaurant Registration': 'تسجيل المطعم',
    'Create Restaurant Account': 'إنشاء حساب مطعم',
    'Register your restaurant to start accepting orders':
        'سجّل مطعمك لبدء استقبال الطلبات',
    'Already have an account? ': 'لديك حساب بالفعل؟ ',
    'Please enter your email address': 'يرجى إدخال عنوان بريدك الإلكتروني',
    'Please enter a new password': 'يرجى إدخال كلمة مرور جديدة',
    'Password must be at least 6 characters':
        'يجب ألا تقل كلمة المرور عن 6 أحرف',
    'Send Reset Link': 'إرسال رابط إعادة التعيين',
    'Back to Login': 'العودة إلى تسجيل الدخول',
    'Check your email': 'تحقق من بريدك الإلكتروني',
    'Reset Password': 'إعادة تعيين كلمة المرور',
    'Registration failed': 'فشل إنشاء الحساب',
    'Google sign-in failed': 'فشل تسجيل الدخول باستخدام Google',
    'We need a few more details before you continue.':
        'نحتاج إلى بعض التفاصيل الإضافية قبل المتابعة.',
    'Full Name': 'الاسم الكامل',
    'Phone Number': 'رقم الهاتف',
    'Vehicle Type (e.g., Car, Motorcycle, Bicycle)':
        'نوع المركبة (مثل سيارة أو دراجة نارية أو دراجة هوائية)',
    'Vehicle type': 'نوع المركبة',
    'License number': 'رقم الرخصة',
    'Continue': 'متابعة',
    'Vehicle type is required': 'نوع المركبة مطلوب',
    'License number is required': 'رقم الرخصة مطلوب',
    'Email is required': 'البريد الإلكتروني مطلوب',
    'Please enter a valid email address': 'يرجى إدخال عنوان بريد إلكتروني صالح',
    'Password is required': 'كلمة المرور مطلوبة',
    'Password must be at least 6 characters long':
        'يجب ألا تقل كلمة المرور عن 6 أحرف',
    'Please confirm your password': 'يرجى تأكيد كلمة المرور',
    'Passwords do not match': 'كلمتا المرور غير متطابقتين',
    'Name is required': 'الاسم مطلوب',
    'Name must be at least 2 characters long': 'يجب ألا يقل الاسم عن حرفين',
    'Name must be less than 50 characters': 'يجب ألا يزيد الاسم عن 50 حرفًا',
    'Phone number is required': 'رقم الهاتف مطلوب',
    'Please enter a valid phone number': 'يرجى إدخال رقم هاتف صالح',
    'Create Account': 'إنشاء حساب',
    'Forgot Password': 'نسيت كلمة المرور',
    'Reset your password': 'أعد تعيين كلمة المرور',
    'Enter your email address and we\'ll send you a link to reset your password.':
        'أدخل عنوان بريدك الإلكتروني وسنرسل إليك رابطًا لإعادة تعيين كلمة المرور.',
    'We\'ve sent a password reset link to {email}':
        'أرسلنا رابط إعادة تعيين كلمة المرور إلى {email}',
    'Create new password': 'أنشئ كلمة مرور جديدة',
    'Enter a new password for {email}': 'أدخل كلمة مرور جديدة لـ {email}',
    'Password reset successful!': 'تمت إعادة تعيين كلمة المرور بنجاح!',
    'Your password has been successfully reset. You can now log in with your new password.':
        'تمت إعادة تعيين كلمة المرور بنجاح. يمكنك الآن تسجيل الدخول باستخدام كلمة المرور الجديدة.',
    'Go to Login': 'الانتقال إلى تسجيل الدخول',
    'Enter your email address': 'أدخل عنوان بريدك الإلكتروني',
    'New Password': 'كلمة المرور الجديدة',
    'Enter your new password': 'أدخل كلمة المرور الجديدة',
    'Confirm Password': 'تأكيد كلمة المرور',
    'Confirm your new password': 'أكد كلمة المرور الجديدة',
    'Password reset email sent! Check your inbox.':
        'تم إرسال رسالة إعادة تعيين كلمة المرور. تحقق من بريدك الوارد.',
    'Reset email sent again!': 'تم إرسال رسالة إعادة التعيين مجددًا.',
    'Resend Email': 'إعادة إرسال البريد الإلكتروني',
    'All Restaurants': 'جميع المطاعم',
    'Sort by Delivery Time': 'ترتيب حسب وقت التوصيل',
    'Sort by Delivery Fee': 'ترتيب حسب رسوم التوصيل',
    'Sort by Name': 'ترتيب حسب الاسم',
    'Delivery Time': 'وقت التوصيل',
    'Delivery Fee': 'رسوم التوصيل',
    'Default': 'افتراضي',
    'Sorted by {option}': 'الترتيب حسب {option}',
    'No restaurants available': 'لا توجد مطاعم متاحة',
    'No restaurants found': 'لم يتم العثور على مطاعم',
    'Check back later for new restaurants':
        'تحقق لاحقًا للاطلاع على المطاعم الجديدة',
    'Try searching with different keywords': 'جرّب البحث باستخدام كلمات أخرى',
    'Search restaurants...': 'ابحث عن المطاعم...',
    'Food Details': 'تفاصيل الطعام',
    'Menu item not found': 'لم يتم العثور على هذا الصنف',
    'View Cart': 'عرض السلة',
    'Added to favorites': 'تمت الإضافة إلى المفضلة',
    'Removed from favorites': 'تمت الإزالة من المفضلة',
    'Categories': 'الفئات',
    'Allergens': 'مسببات الحساسية',
    'From Restaurant': 'من المطعم',
    'Quantity': 'الكمية',
    'Add to Cart - {price}': 'أضف إلى السلة - {price}',
    'This item is currently unavailable': 'هذا الصنف غير متاح حاليًا',
    '{item} x{quantity} added to cart':
        'تمت إضافة {item} × {quantity} إلى السلة',
    'Shopping Cart': 'سلة التسوق',
    'Your cart is empty': 'سلة التسوق فارغة',
    'Add some delicious food to get started': 'أضف بعض الأطعمة الشهية للبدء',
    'Subtotal:': 'المجموع الفرعي:',
    'Delivery Fee:': 'رسوم التوصيل:',
    'Tax:': 'الضريبة:',
    'Total:': 'الإجمالي:',
    'Tax': 'الضريبة',
    'Error: {error}': 'خطأ: {error}',
    'Proceed to Checkout': 'المتابعة إلى إتمام الطلب',
    'Review Order': 'مراجعة الطلب',
    'Please review your order details:': 'يرجى مراجعة تفاصيل طلبك:',
    'Items': 'الأصناف',
    'Subtotal': 'المجموع الفرعي',
    'Total': 'الإجمالي',
    'Delivery Address: {address}': 'عنوان التوصيل: {address}',
    'No address set': 'لم يتم تحديد عنوان',
    'Proceed to Payment': 'المتابعة إلى الدفع',
    'Please add a delivery address first': 'يرجى إضافة عنوان للتوصيل أولاً',
    'Payment succeeded but order creation failed: {error}':
        'تم الدفع بنجاح، لكن تعذر إنشاء الطلب: {error}',
    'Payment failed. Please try again.':
        'فشلت عملية الدفع. يرجى المحاولة مجددًا.',
    'Payment': 'الدفع',
    'Order Summary': 'ملخص الطلب',
    'Order ID:': 'رقم الطلب:',
    'Total Amount:': 'المبلغ الإجمالي:',
    'Payment Method': 'طريقة الدفع',
    'Dahabiya card': 'بطاقة الذهبية',
    'CIB card': 'بطاقة CIB',
    'Coming soon': 'قريبًا',
    'Available now': 'متاح الآن',
    'Online payments with Dahabiya and CIB are coming soon.':
        'الدفع عبر الإنترنت باستخدام الذهبية وCIB قادم قريبًا.',
    'Online payments are not available yet. Pay cash on delivery for now.':
        'الدفع الإلكتروني غير متاح حاليًا. يرجى الدفع نقدًا عند الاستلام.',
    'Credit/Debit Card': 'بطاقة ائتمان/خصم',
    'Cash on Delivery': 'الدفع نقدًا عند التوصيل',
    'Card Details': 'بيانات البطاقة',
    'Card Number': 'رقم البطاقة',
    'Expiry Date': 'تاريخ الانتهاء',
    'CVV': 'رمز التحقق',
    'Required': 'مطلوب',
    'Invalid format': 'تنسيق غير صالح',
    'Invalid CVV': 'رمز CVV غير صالح',
    'Cardholder Name': 'اسم حامل البطاقة',
    'Billing Address': 'عنوان الفوترة',
    'Processing Payment...': 'جارٍ معالجة الدفع...',
    'Pay {amount}': 'ادفع {amount}',
    'Your payment information is secure and encrypted.':
        'معلومات الدفع الخاصة بك آمنة ومشفرة.',
    'Order sent to the store. You pay cash on delivery.':
        'أُرسل الطلب إلى المحل. تدفع نقدا عند الاستلام.',
    'Payment successful! Transaction ID: {id}':
        'تم الدفع بنجاح! رقم المعاملة: {id}',
    'Payment failed: {error}': 'فشلت عملية الدفع: {error}',
    'Please enter card number': 'يرجى إدخال رقم البطاقة',
    'Card number must be 16 digits': 'يجب أن يتكون رقم البطاقة من 16 رقمًا',
    'Please enter cardholder name': 'يرجى إدخال اسم حامل البطاقة',
    'Please enter billing address': 'يرجى إدخال عنوان الفوترة',
    'Delivery Fee Breakdown': 'تفاصيل رسوم التوصيل',
    'Close': 'إغلاق',
    'Retry': 'إعادة المحاولة',
    'View All': 'عرض الكل',
    'Restaurant Status': 'حالة المطعم',
    'Updating status...': 'جارٍ تحديث الحالة...',
    'Save': 'حفظ',
    'Change Photo': 'تغيير الصورة',
    'Restaurant Analytics': 'تحليلات المطعم',
    'Email Support': 'الدعم عبر البريد الإلكتروني',
    'OK': 'حسنًا',
    'Phone Support': 'الدعم عبر الهاتف',
    'Restaurant Setup': 'إعداد المطعم',
    'Delivery Time (min)': 'مدة التوصيل (دقيقة)',
    'Restaurant setup completed successfully!': 'تم إعداد المطعم بنجاح!',
    'Profile updated successfully!': 'تم تحديث الملف الشخصي بنجاح!',
    'Sign out': 'تسجيل الخروج',
    'Account approval': 'الموافقة على الحساب',
    'Your application was declined': 'تم رفض طلبك',
    'Your restaurant account is awaiting approval':
        'حساب مطعمك بانتظار الموافقة',
    'An operator reviewed your account and declined it. Contact support if you think this is a mistake.':
        'راجع المسؤول حسابك ورفضه. تواصل مع الدعم إذا كنت تعتقد أن ذلك حدث عن طريق الخطأ.',
    'You can sign in, but restaurant, menu, and order-management features will remain unavailable until an operator approves your account.':
        'يمكنك تسجيل الدخول، لكن ميزات المطعم والقائمة وإدارة الطلبات ستظل غير متاحة حتى يوافق المسؤول على حسابك.',
    'Check approval status': 'التحقق من حالة الموافقة',
    'Could not check approval status: {error}':
        'تعذر التحقق من حالة الموافقة: {error}',
    'Edit Profile': 'تعديل الملف الشخصي',
    'Order History': 'سجل الطلبات',
    'Favorites': 'المفضلة',
    'Addresses': 'العناوين',
    'Payment Methods': 'طرق الدفع',
    'Notifications': 'الإشعارات',
    'Help & Support': 'المساعدة والدعم',
    'About': 'حول التطبيق',
    'Actions': 'الإجراءات',
    'Sign Out': 'تسجيل الخروج',
    'Logout': 'تسجيل الخروج',
    'Are you sure you want to sign out?': 'هل تريد بالتأكيد تسجيل الخروج؟',
    'Are you sure you want to logout?': 'هل تريد بالتأكيد تسجيل الخروج؟',
    'Cancel': 'إلغاء',
    'Delivery Driver': 'سائق توصيل',
    'Driver Information': 'معلومات السائق',
    'Account Information': 'معلومات الحساب',
    'Restaurant Owner': 'مالك المطعم',
    'Restaurant Information': 'معلومات المطعم',
    'Restaurant Name': 'اسم المطعم',
    'Description': 'الوصف',
    'Address': 'العنوان',
    'Phone': 'الهاتف',
    'Email': 'البريد الإلكتروني',
    'Name': 'الاسم',
    'Vehicle Type': 'نوع المركبة',
    'License Number': 'رقم الرخصة',
    'Status': 'الحالة',
    'Member Since': 'عضو منذ',
    'Not provided': 'غير متوفر',
    'Offline': 'غير متصل',
    'Busy': 'مشغول',
    'On Delivery': 'في مهمة توصيل',
    'Vehicle Settings': 'إعدادات المركبة',
    'Earnings': 'الأرباح',
    'Analytics': 'التحليلات',
    'Restaurant is now open for orders!': 'المطعم متاح الآن لاستقبال الطلبات!',
    'Restaurant is now closed. Orders are disabled.':
        'المطعم مغلق الآن. تم إيقاف استقبال الطلبات.',
    'No addresses saved': 'لا توجد عناوين محفوظة',
    'Manage Addresses': 'إدارة العناوين',
    'Customer Orders': 'طلبات العملاء',
    'Order Tracking': 'تتبع الطلب',
    'Driver Location': 'موقع السائق',
    'Your delivery driver': 'سائق التوصيل الخاص بك',
    'Driver location: Active': 'موقع السائق: نشط',
    'Call Driver': 'الاتصال بالسائق',
    'Track Live': 'التتبع المباشر',
    'Contacting support...': 'جارٍ التواصل مع الدعم...',
    'Order Placed Successfully!': 'تم تقديم الطلب بنجاح!',
    '{count} orders': '{count} طلبات',
    'Your order was sent to the store. We will tell you as soon as it accepts it.':
        'أُرسل طلبك إلى المحل. سنخبرك فور قبوله.',
    'Your orders were sent to the stores. We will tell you as soon as they accept them.':
        'أُرسلت طلباتك إلى المحلات. سنخبرك فور قبولها.',
    'Continue Shopping': 'متابعة التسوق',
    'Live Tracking': 'التتبع المباشر',
    'All items have free delivery!': 'جميع الأصناف توصيلها مجاني!',
    'Track Order': 'تتبع الطلب',
    'Share Snako': 'مشاركة سنَكو',
    'Share profile': 'مشاركة الملف الشخصي',
    'Copy link': 'نسخ الرابط',
    'Order #{id} cancelled': 'تم إلغاء الطلب رقم {id}',
    'Location is off, so stores cannot see how close you are. Allow location for this site in your browser or phone settings.':
        'الموقع متوقف، لذلك لا تستطيع المتاجر معرفة مدى قربك. اسمح بتحديد الموقع لهذا الموقع من إعدادات المتصفح أو الهاتف.',
    'Login failed': 'فشل تسجيل الدخول',
    'Breakdown:': 'التفاصيل:',
    'Free delivery applied': 'تم تطبيق التوصيل المجاني',
    'Delivery fees by item:': 'رسوم التوصيل حسب الصنف:',
    'Total Delivery Fee:': 'إجمالي رسوم التوصيل:',
    'Qty: {quantity}': 'الكمية: {quantity}',
    'Share dish': 'مشاركة الطبق',
    'Share restaurant': 'مشاركة المطعم',
    'No food items found in this category': 'لا توجد أطباق في هذه الفئة',
    'Popular Food Items': 'الأطباق الشائعة',
    'No food items available': 'لا توجد أطباق متاحة',
    'CLOSED': 'مغلق',
    '{fee} delivery': 'التوصيل {fee}',
    'Order pending - waiting for confirmation':
        'الطلب قيد الانتظار - في انتظار التأكيد',
    'Order confirmed - restaurant is preparing':
        'تم تأكيد الطلب - المطعم يحضّره',
    'Restaurant is preparing your order': 'المطعم يحضّر طلبك',
    'Order is ready - driver is on the way': 'الطلب جاهز - السائق في الطريق',
    'Driver has picked up your order - delivering now':
        'استلم السائق طلبك - جارٍ التوصيل',
    'Order was cancelled': 'تم إلغاء الطلب',
    'Auto-follow ON': 'المتابعة التلقائية مفعّلة',
    'Auto-follow OFF': 'المتابعة التلقائية متوقفة',
    'Waiting for driver location...': 'في انتظار موقع السائق...',
    'Order ID': 'رقم الطلب',
    'Orders Placed': 'الطلبات المرسلة',
    'Total Amount': 'المبلغ الإجمالي',
    'Support': 'الدعم',
    'Order placed, waiting for confirmation':
        'تم إرسال الطلب، في انتظار التأكيد',
    'Order confirmed by restaurant': 'أكّد المطعم الطلب',
    'Order is ready for pickup': 'الطلب جاهز للاستلام',
    'Driver is on the way to you': 'السائق في الطريق إليك',
    'Order delivered successfully': 'تم توصيل الطلب بنجاح',
    'Estimated delivery: {time}': 'وقت التوصيل المتوقع: {time}',
    'Driver ID: {id}': 'رقم السائق: {id}',
    'Speed: {speed} km/h': 'السرعة: {speed} كم/س',
    'Version {version}': 'الإصدار {version}',
    'Cash on delivery. Dahabiya and CIB card payments are coming soon.':
        'الدفع نقدًا عند الاستلام. الدفع ببطاقة الذهبية وCIB قريبًا.',
    'Tap to view full map': 'اضغط لعرض الخريطة كاملة',
    'This restaurant has no menu items available':
        'لا توجد أطباق متاحة في هذا المطعم',
    'Delicious food delivered to your door': 'طعام لذيذ يصل إلى بابك',
    'Your Order is Being Delivered': 'طلبك في الطريق إليك',
    'Driver assigned': 'تم تعيين السائق',
    'Waiting for confirmation': 'في انتظار التأكيد',
    'Order confirmed - being prepared': 'تم تأكيد الطلب - قيد التحضير',
    'Order ready - driver on the way': 'الطلب جاهز - السائق في الطريق',
    'Driver is delivering your order': 'السائق يوصل طلبك',
    'Order in progress': 'الطلب قيد التنفيذ',
    'Restaurant is currently closed': 'المطعم مغلق حاليًا',
    'This restaurant is not accepting orders at the moment':
        'هذا المطعم لا يستقبل الطلبات حاليًا',
    'This restaurant is currently closed and not accepting orders':
        'هذا المطعم مغلق حاليًا ولا يستقبل الطلبات',
    'Create Driver Account': 'إنشاء حساب سائق',
    'Unknown error': 'خطأ غير معروف',
    'Restaurant location not available. Please check the order details.':
        'موقع المطعم غير متوفر. يرجى التحقق من تفاصيل الطلب.',
    'To Customer': 'إلى الزبون',
    'To Restaurant': 'إلى المطعم',
    'Loading map and locations...': 'جارٍ تحميل الخريطة والمواقع...',
    'Delivering to Customer': 'التوصيل إلى الزبون',
    'Pickup from Restaurant': 'الاستلام من المطعم',
    'Deliver with us': 'وصّل معنا',
    'Price': 'السعر',
    'Cash on delivery': 'الدفع عند الاستلام',
    'Paid by card': 'مدفوع بالبطاقة',
    'Waiting for the driver to accept': 'في انتظار قبول السائق',
    'Error: Restaurant location not found. Please check restaurant settings.':
        'خطأ: لم يتم العثور على موقع المطعم. يرجى التحقق من إعدادات المطعم.',
    'Manage your restaurant or store': 'أدر مطعمك أو متجرك',
    'Reviews': 'التقييمات',
    'Accepting orders from customers': 'يستقبل الطلبات من الزبائن',
    'Not accepting orders from customers': 'لا يستقبل الطلبات من الزبائن',
    'Copy this link': 'انسخ هذا الرابط',
    'You signed up with Google. Add a password to also sign in with your email. Google sign-in keeps working.':
        'سجّلت بحساب Google. أضف كلمة مرور لتدخل أيضا ببريدك. يبقى الدخول بـ Google يعمل.',
    'Password added': 'تمت إضافة كلمة المرور',
    'You can now sign in with {email} and this password, or with Google.':
        'يمكنك الآن الدخول بـ {email} وهذه الكلمة، أو بحساب Google.',
    'Google confirmation was cancelled.': 'تم إلغاء التأكيد بحساب Google.',
    'Another account already uses this email with a password.':
        'حساب آخر يستعمل هذا البريد مع كلمة مرور.',
    'For {email}. You will also be able to sign in with this email and password.':
        'للحساب {email}. ستتمكن أيضا من الدخول بهذا البريد وكلمة المرور.',
    'Save password': 'حفظ كلمة المرور',
    'Security': 'الأمان',
    'You sign in with: {methods}': 'تسجّل الدخول بـ: {methods}',
    'Email and password': 'البريد وكلمة المرور',
    'Change password': 'تغيير كلمة المرور',
    'Forgot your current password?': 'نسيت كلمة المرور الحالية؟',
    'We email you a link to choose a new one':
        'نرسل لك رابطا إلى بريدك لاختيار كلمة جديدة',
    'Set a password': 'إنشاء كلمة مرور',
    'You signed up with Google. Add a password to also sign in with your email. We email you a link to choose it.':
        'سجّلت بحساب Google. أضف كلمة مرور لتدخل أيضا ببريدك. نرسل لك رابطا إلى بريدك لاختيارها.',
    'We sent a link to {email}. Open it and choose your password. Then you can also sign in with your email and this password.':
        'أرسلنا رابطا إلى {email}. افتحه واختر كلمة المرور. بعدها يمكنك الدخول أيضا ببريدك وهذه الكلمة.',
    'We sent a link to {email}. Open it and choose a new password. Check your spam folder if you do not see it.':
        'أرسلنا رابطا إلى {email}. افتحه واختر كلمة مرور جديدة. تحقق من مجلد الرسائل غير المرغوبة إن لم تجده.',
    'Could not send the email. Check your connection and try again.':
        'تعذر إرسال البريد. تحقق من الاتصال وحاول مجددا.',
    'Your current password is not correct.': 'كلمة المرور الحالية غير صحيحة.',
    'Too many tries. Wait a few minutes and try again.':
        'محاولات كثيرة. انتظر بضع دقائق ثم حاول مجددا.',
    'Choose a stronger password.': 'اختر كلمة مرور أقوى.',
    'No connection. Check your internet and try again.':
        'لا يوجد اتصال. تحقق من الإنترنت وحاول مجددا.',
    'For your safety, sign out and sign in again, then retry.':
        'لأمانك، سجّل الخروج ثم الدخول من جديد وأعد المحاولة.',
    'Something went wrong. Please try again.': 'حدث خطأ. حاول مجددا.',
    'Your password was changed.': 'تم تغيير كلمة المرور.',
    'Current password': 'كلمة المرور الحالية',
    'New password': 'كلمة المرور الجديدة',
    'Repeat the new password': 'أعد كتابة كلمة المرور الجديدة',
    'Enter your current password': 'أدخل كلمة المرور الحالية',
    'Use at least 8 characters': 'استعمل 8 أحرف على الأقل',
    'Use letters and numbers': 'استعمل حروفا وأرقاما',
    'Choose a password different from the current one':
        'اختر كلمة مرور مختلفة عن الحالية',
    'The two new passwords are not the same':
        'كلمتا المرور الجديدتان غير متطابقتين',
    'Save new password': 'حفظ كلمة المرور الجديدة',
    'Opening the store for the Snako team…': 'جارٍ فتح المتجر لفريق سناكو…',
    'This setup link is not valid any more. Open the store again from the admin panel.':
        'رابط الإعداد هذا لم يعد صالحا. افتح المتجر مجددا من لوحة الإدارة.',
    'Finish and ask the partner to review?':
        'إنهاء الإعداد وطلب المراجعة من الشريك؟',
    'The partner gets a notification to check the store and menu you set up, and to confirm it.':
        'يصل الشريك إشعار ليراجع المتجر والقائمة التي جهزتها ويؤكدها.',
    'Note for the partner (optional)': 'ملاحظة للشريك (اختياري)',
    'Finish and notify': 'إنهاء وإشعار الشريك',
    'Admin mode ({admin}): changes are saved to this partner\'s store.':
        'وضع الإدارة ({admin}): التغييرات تُحفظ في متجر هذا الشريك.',
    'Exit': 'خروج',
    'Finish setup': 'إنهاء الإعداد',
    'Admin session ended. You can close this tab.':
        'انتهت جلسة الإدارة. يمكنك إغلاق هذه الصفحة.',
    'The Snako team set up your store': 'جهّز فريق سناكو متجرك',
    'Check your dishes, prices, photos and opening hours. Change anything that is not right, then confirm.':
        'راجع أطباقك وأسعارك وصورك وأوقات العمل. عدّل أي شيء غير صحيح، ثم أكّد.',
    'Review menu': 'مراجعة القائمة',
    'Confirm, all is correct': 'تأكيد، كل شيء صحيح',
    'Outside delivery': 'توصيل خارج سناكو',
    'Your QR codes include your affiliate link: stores and drivers who join from them count for you.':
        'رموز QR الخاصة بك تحمل رابط التسويق بالعمولة: المحلات والسائقون الذين ينضمون منها يُحسبون لك.',
    'Normal QR codes. Join the affiliate program in Profile to earn from people who join from them.':
        'رموز QR عادية. انضم إلى برنامج التسويق بالعمولة من الملف الشخصي لتربح من الذين ينضمون منها.',
    'Open outside deliveries': 'فتح توصيلات خارج سناكو',
    'Important for iPhone users': 'مهم لمستخدمي iPhone',
    'Watch this short video to set up Snako on your iPhone, so it works well and you get your notifications.':
        'شاهد هذا الفيديو القصير لإعداد سناكو على iPhone حتى يعمل جيدا وتصلك الإشعارات.',
    'Don\'t show this again': 'لا تظهر هذا مجددا',
    'Welcome to Snako Driver': 'مرحبا بك في سناكو للسائقين',
    'Watch this short video to see how to register as a Snako driver step by step.':
        'شاهد هذا الفيديو القصير لتعرف كيف تسجّل كسائق في سناكو خطوة بخطوة.',
    'Watch how the affiliate program works':
        'شاهد كيف يعمل برنامج التسويق بالعمولة',
    'Location (GPS) is off on this phone. Turn it on, then try again.':
        'الموقع (GPS) متوقف في هذا الهاتف. فعّله ثم حاول مجددا.',
    'Location is blocked for this website. Allow it in your browser settings, then try again.':
        'الموقع محظور لهذا الموقع. اسمح به من إعدادات المتصفح ثم حاول مجددا.',
    'Snako is not allowed to use your location. Tap Allow, then try again.':
        'سناكو غير مسموح له باستخدام موقعك. اضغط سماح ثم حاول مجددا.',
    'Location is blocked for Snako. Open settings > Permissions > Location > Allow.':
        'الموقع محظور لسناكو. افتح الإعدادات > الأذونات > الموقع > سماح.',
    'Could not find your position. Go near a window or search your address above.':
        'تعذر تحديد موقعك. اقترب من نافذة أو ابحث عن عنوانك في الأعلى.',
    'Turn on location': 'تفعيل الموقع',
    'Open settings': 'فتح الإعدادات',
    'Try again': 'حاول مجددا',
    'Allow location on your iPhone': 'اسمح بالموقع على iPhone',
    'Snako needs your location for delivery. Location is blocked for this website.':
        'يحتاج سناكو إلى موقعك من أجل التوصيل. الموقع محظور لهذا الموقع.',
    'Open Settings > Privacy & Security > Location Services and make sure it is on.':
        'افتح الإعدادات > الخصوصية والأمن > خدمات الموقع وتأكد أنها مفعّلة.',
    'In the same list, tap "Safari Websites" and choose "While Using the App".':
        'في نفس القائمة اضغط "مواقع Safari" واختر "أثناء استخدام التطبيق".',
    'In Safari: tap "aA" in the address bar > Website Settings > Location > Allow.':
        'في Safari: اضغط "aA" في شريط العنوان > إعدادات الموقع > الموقع > سماح.',
    'Allow location in your browser': 'اسمح بالموقع في متصفحك',
    'Open Permissions (or Site settings) > Location.':
        'افتح الأذونات (أو إعدادات الموقع) > الموقع.',
    'Check that location (GPS) is turned on in your phone settings.':
        'تأكد أن الموقع (GPS) مفعّل في إعدادات الهاتف.',
    'On iPhone: add Snako to your Home Screen to get notifications':
        'على iPhone: أضف سناكو إلى الشاشة الرئيسية لتصلك الإشعارات',
    'Update your iPhone to iOS 16.4 or newer':
        'حدّث iPhone إلى iOS 16.4 أو أحدث',
    'This browser cannot show notifications': 'هذا المتصفح لا يدعم الإشعارات',
    'Blocked in iPhone Settings. Tap to see how to allow them.':
        'الإشعارات محظورة في إعدادات iPhone. اضغط لمعرفة طريقة السماح بها.',
    'Blocked in browser settings. Tap to see how to allow them.':
        'الإشعارات محظورة في إعدادات المتصفح. اضغط لمعرفة طريقة السماح بها.',
    'Add Snako to your Home Screen': 'أضف سناكو إلى الشاشة الرئيسية',
    'iPhone only allows notifications for websites added to the Home Screen. It takes 30 seconds:':
        'لا يسمح iPhone بالإشعارات إلا للمواقع المضافة إلى الشاشة الرئيسية. يستغرق الأمر 30 ثانية:',
    'In Safari, tap the Share button (the square with an arrow) at the bottom of the screen.':
        'في Safari، اضغط على زر المشاركة (المربع والسهم) أسفل الشاشة.',
    'Scroll down, tap "Add to Home Screen", then tap "Add".':
        'مرّر للأسفل واضغط "إضافة إلى الشاشة الرئيسية" ثم "إضافة".',
    'Close Safari and open {app} from the new icon on your Home Screen.':
        'أغلق Safari وافتح {app} من الأيقونة الجديدة على الشاشة الرئيسية.',
    'Sign in again (the Home Screen app has its own login).':
        'سجّل الدخول من جديد (تطبيق الشاشة الرئيسية له تسجيل دخول خاص).',
    'Tap "Allow" for notifications, then "Allow" on the iPhone prompt.':
        'اضغط "سماح" للإشعارات، ثم "سماح" في نافذة iPhone.',
    'Update your iPhone': 'حدّث جهاز iPhone',
    'Website notifications need iOS 16.4 or newer.':
        'إشعارات المواقع تحتاج iOS 16.4 أو أحدث.',
    'Open Settings > General > Software Update and install the update.':
        'افتح الإعدادات > عام > تحديث البرامج وثبّت التحديث.',
    'Then, in Safari, add Snako to your Home Screen and open it from there.':
        'ثم من Safari أضف سناكو إلى الشاشة الرئيسية وافتحه من هناك.',
    'Notifications are not available here': 'الإشعارات غير متاحة هنا',
    'This browser cannot show Snako notifications.':
        'هذا المتصفح لا يستطيع عرض إشعارات سناكو.',
    'Open Snako in Chrome (Android, computer) or Safari (iPhone, Mac).':
        'افتح سناكو في Chrome (أندرويد، الحاسوب) أو Safari (iPhone، Mac).',
    'On Android you can also install the Snako app.':
        'على أندرويد يمكنك أيضا تثبيت تطبيق سناكو.',
    'Allow notifications in iPhone Settings':
        'اسمح بالإشعارات من إعدادات iPhone',
    'Notifications for Snako were turned off on this iPhone.':
        'إشعارات سناكو متوقفة على هذا الجهاز.',
    'Open the iPhone Settings app.': 'افتح تطبيق الإعدادات في iPhone.',
    'Tap Notifications, then {app} in the list.':
        'اضغط الإشعارات، ثم {app} في القائمة.',
    'Turn on "Allow Notifications" (and Sounds).':
        'فعّل "السماح بالإشعارات" (والأصوات).',
    'Come back to {app} and tap "Check again".':
        'ارجع إلى {app} واضغط "تحقق مجددا".',
    'Allow notifications in your browser': 'اسمح بالإشعارات في متصفحك',
    'Notifications for this website are blocked.': 'إشعارات هذا الموقع محظورة.',
    'Tap the lock or settings icon to the left of the website address.':
        'اضغط على أيقونة القفل أو الإعدادات بجانب عنوان الموقع.',
    'Open Permissions (or Site settings) > Notifications.':
        'افتح الأذونات (أو إعدادات الموقع) > الإشعارات.',
    'Choose "Allow".': 'اختر "سماح".',
    'Come back here and tap "Check again".': 'ارجع هنا واضغط "تحقق مجددا".',
    'Check again': 'تحقق مجددا',
    'Got it': 'فهمت',
    'How?': 'كيف؟',
    'What do you want to eat?': 'ماذا تريد أن تأكل؟',
    'Offers': 'العروض',
    'Discounts applied automatically in your cart':
        'تخفيضات تُطبَّق تلقائيا في سلّتك',
    'Most ordered': 'الأكثر طلبا',
    'Tap + to add it to your cart': 'اضغط + لإضافته إلى سلّتك',
    '🔥 Top': '🔥 الأفضل',
    'See all': 'عرض الكل',
    'Dishes': 'الأطباق',
    'Nothing found': 'لا توجد نتائج',
    'Try another word or another category': 'جرّب كلمة أخرى أو صنفا آخر',
    'Show everything': 'عرض الكل',
    'Add to cart': 'أضف إلى السلة',
    '{item} added to cart': 'تمت إضافة {item} إلى السلة',
    'View cart': 'عرض السلة',
    'Less': 'أقل',
    'More': 'أكثر',
    'The store is closed': 'المحل مغلق',
    'See the full menu': 'عرض القائمة كاملة',
    'Your note for this dish': 'ملاحظتك على هذا الطبق',
    'For example: no onions, extra sauce, well done…':
        'مثلا: بدون بصل، صلصة إضافية، مطهو جيدا…',
    'Up to 3 photos. The first one is the main photo.':
        'حتى 3 صور. الصورة الأولى هي الرئيسية.',
    'A dish can have up to 3 photos.': 'يمكن إضافة 3 صور للطبق كحد أقصى.',
    'Main': 'الرئيسية',
    'Remove photo': 'حذف الصورة',
    'Tell us more (optional)': 'أخبرنا أكثر (اختياري)',
    'Skip': 'تخطي',
    'I changed my mind': 'غيّرت رأيي',
    'I ordered by mistake': 'طلبت بالخطأ',
    'It is taking too long': 'الطلب يتأخر كثيرا',
    'Wrong address or details': 'عنوان أو معلومات خاطئة',
    'The price is too high': 'السعر مرتفع',
    'Out of stock / an ingredient is missing': 'نفد المخزون / مكوّن غير متوفر',
    'Too busy / overloaded': 'مشغول جدا / ضغط كبير',
    'We are closing soon': 'سنغلق قريبا',
    'The address is too far': 'العنوان بعيد جدا',
    'The order looks suspicious': 'الطلب يبدو مشبوها',
    'I did not hear the alarm': 'لم أسمع التنبيه',
    'I was busy with other customers': 'كنت مشغولا بزبائن آخرين',
    'The phone or app was closed': 'الهاتف أو التطبيق كان مغلقا',
    'The store was closed': 'المحل كان مغلقا',
    'Internet problem': 'مشكلة في الإنترنت',
    'Why do you want to cancel?': 'لماذا تريد الإلغاء؟',
    'Your order will be cancelled. Tell us why so we can improve.':
        'سيتم إلغاء طلبك. أخبرنا السبب لنتحسن.',
    'Your order was cancelled.': 'تم إلغاء طلبك.',
    'Could not cancel the order. It may already be on its way.':
        'تعذر إلغاء الطلب. ربما هو في الطريق.',
    'Why are you cancelling this order?': 'لماذا تلغي هذا الطلب؟',
    'The customer is told the order was cancelled. Your reason helps the Snako team.':
        'سيُبلَّغ الزبون بإلغاء الطلب. سببك يساعد فريق سناكو.',
    'Why are you declining this order?': 'لماذا ترفض هذا الطلب؟',
    'You missed an order': 'فاتك طلب',
    'Order #{id} was cancelled because nobody answered within 5 minutes. Why could you not answer it?':
        'أُلغي الطلب #{id} لأن لا أحد ردّ خلال 5 دقائق. لماذا لم تتمكن من الرد؟',
    'Special price for this customer': 'سعر خاص لهذا الزبون',
    'Type the final prices for order #{id}. They can only be lower than now.':
        'اكتب الأسعار النهائية للطلب #{id}. يمكن فقط أن تكون أقل من الحالية.',
    'Food price (DZD)': 'سعر الأكل (دج)',
    'Delivery fee (DZD)': 'سعر التوصيل (دج)',
    'Now: {amount}': 'الآن: {amount}',
    'Message to the customer (optional)': 'رسالة إلى الزبون (اختياري)',
    'New total: {new} (was {old})': 'المجموع الجديد: {new} (كان {old})',
    'Give this price': 'اعتماد هذا السعر',
    'Special price saved. The customer was notified.':
        'تم حفظ السعر الخاص وإبلاغ الزبون.',
    '🎁 Special price: {new} (was {old})': '🎁 سعر خاص: {new} (كان {old})',
    '🎁 Special price from the store: {new} (was {old})':
        '🎁 سعر خاص من المحل: {new} (كان {old})',
    '🔥 Offer {title}: -{amount}': '🔥 عرض {title}: -{amount}',
    'Deliver to': 'التوصيل إلى',
    'A special price can only be lower than the original price.':
        'السعر الخاص يجب أن يكون أقل من السعر الأصلي.',
    'Offers & store note': 'العروض وملاحظة المحل',
    'New offer': 'عرض جديد',
    'Your offers': 'عروضك',
    'Customers see running offers on your store page, the discount is applied in their cart, and they get a notification when an offer starts.':
        'يرى الزبائن العروض الجارية في صفحة محلك، ويُطبَّق التخفيض في سلّتهم، ويصلهم إشعار عند بدء العرض.',
    'Could not load your offers.': 'تعذر تحميل عروضك.',
    'No offers yet': 'لا توجد عروض بعد',
    'Tap “New offer” to give customers a discount.':
        'اضغط «عرض جديد» لتمنح الزبائن تخفيضا.',
    'Paused': 'متوقف',
    'Running': 'جارٍ',
    'Scheduled': 'مبرمج',
    'Ended': 'انتهى',
    'From': 'من',
    'Until': 'حتى',
    'No end date': 'بدون تاريخ نهاية',
    'From {amount}': 'ابتداء من {amount}',
    'Delete this offer?': 'حذف هذا العرض؟',
    'Pause': 'إيقاف مؤقت',
    'Resume': 'استئناف',
    'Give the offer a short title.': 'أعط العرض عنوانا قصيرا.',
    'Choose a discount between 1 and 90%.': 'اختر تخفيضا بين 1 و90%.',
    'Enter the amount to take off.': 'أدخل المبلغ المخصوم.',
    'The end must be after the start.': 'يجب أن تكون النهاية بعد البداية.',
    'Title (e.g. Friday discount)': 'العنوان (مثلا: تخفيض الجمعة)',
    'Details (optional)': 'التفاصيل (اختياري)',
    '% off': 'نسبة %',
    'DZD off': 'مبلغ بالدينار',
    'Discount %': 'نسبة التخفيض %',
    'Amount off (DZD)': 'المبلغ المخصوم (دج)',
    'Minimum order (optional)': 'أقل طلب (اختياري)',
    'Starts': 'يبدأ',
    'Now': 'الآن',
    'Change': 'تغيير',
    'Ends': 'ينتهي',
    'No end date (until you pause or delete it)':
        'بدون نهاية (حتى توقفه أو تحذفه)',
    'Create offer': 'إنشاء العرض',
    'Note to customers': 'ملاحظة للزبائن',
    'Shown on your store page, for example when you are very busy.':
        'تظهر في صفحة محلك، مثلا عندما تكون مشغولا جدا.',
    'Delete note': 'حذف الملاحظة',
    'It may take longer than usual, we are very busy.':
        'قد يتأخر الطلب أكثر من المعتاد، نحن مشغولون جدا.',
    'We are overloaded right now, thank you for your patience.':
        'لدينا ضغط كبير الآن، شكرا على صبركم.',
    'Some dishes are not available today.': 'بعض الأطباق غير متوفرة اليوم.',
    'We close early today.': 'نغلق مبكرا اليوم.',
    'Your note': 'ملاحظتك',
    'Show it for': 'مدة الظهور',
    'Until I delete it': 'حتى أحذفها',
    '1 hour': 'ساعة واحدة',
    '3 hours': '3 ساعات',
    'Today (24 hours)': 'اليوم (24 ساعة)',
    'Show note': 'عرض الملاحظة',
    'Replace note': 'استبدال الملاحظة',
    'Discounts for a time or open-ended, and a note to customers':
        'تخفيضات لمدة محددة أو مفتوحة، وملاحظة للزبائن',
    'Applied automatically in your cart.': 'يُطبَّق تلقائيا في سلّتك.',
    'Another location': 'مكان آخر',
    'Deliver to another location': 'التوصيل إلى مكان آخر',
    'Someone else receives the order': 'شخص آخر يستلم الطلب',
    'Their name': 'اسمه',
    'Their phone': 'هاتفه',
    'Report a problem': 'الإبلاغ عن مشكلة',
    'Something is not working?': 'شيء لا يعمل؟',
    'Send feedback or an idea': 'أرسل رأيك أو فكرة',
    'Help us improve Snako Partner': 'ساعدنا في تحسين سناكو للشركاء',
    'Tell the Snako team': 'أخبر فريق سناكو',
    'Problem / bug': 'مشكلة / خلل',
    'Complaint': 'شكوى',
    'Idea': 'فكرة',
    'What happened?': 'ماذا حدث؟',
    'Describe the problem or your idea. For a bug: what you did and what you saw.':
        'صف المشكلة أو فكرتك. عند وجود خلل: ماذا فعلت وماذا رأيت.',
    'Phone or email (optional)': 'الهاتف أو البريد (اختياري)',
    'Please describe it in a few words.': 'من فضلك صفه في بضع كلمات.',
    'Thank you! The Snako team received it.': 'شكرا! وصل إلى فريق سناكو.',
    'Sign in': 'تسجيل الدخول',
    'Create account': 'إنشاء حساب',
    'No notifications yet': 'لا توجد إشعارات بعد',
    'Could not load notifications.': 'تعذر تحميل الإشعارات.',
    'Sign in to place your order': 'سجّل الدخول لتأكيد طلبك',
    'Sign in to order and follow your deliveries.':
        'سجّل الدخول لتطلب وتتابع توصيلاتك.',
    'Your cart is kept. After you sign in, you come back here to finish your order.':
        'سلّتك محفوظة. بعد تسجيل الدخول تعود إلى هنا لإكمال طلبك.',
    'Snako stopped your account because some of your information is wrong or not real. Correct it below to use the app again.':
        'أوقف سناكو حسابك لأن بعض معلوماتك غير صحيحة أو غير حقيقية. صحّحها في الأسفل لتستعمل التطبيق من جديد.',
    'Block {count} of {max}. A third block deletes your account for good and your email and phone can never be used on Snako again.':
        'إيقاف {count} من {max}. الإيقاف الثالث يحذف حسابك نهائيا، ولن يمكن استعمال بريدك أو هاتفك في سناكو مرة أخرى.',
    'Correct my information': 'تصحيح معلوماتي',
    'Think we made a mistake? Contact us:': 'تظن أننا أخطأنا؟ تواصل معنا:',
    'Thank you. Your account works again while our team checks it.':
        'شكرا. حسابك يعمل من جديد بينما يراجعه فريقنا.',
    'This field is required': 'هذا الحقل مطلوب',
    'Enter your real information. False information again can lead to a permanent ban.':
        'أدخل معلوماتك الحقيقية. تكرار المعلومات الخاطئة قد يؤدي إلى حظر نهائي.',
    'Full name': 'الاسم الكامل',
    'Store owner name': 'اسم صاحب المحل',
    'Phone number': 'رقم الهاتف',
    'Enter a valid phone number.': 'أدخل رقم هاتف صحيحا.',
    'Photos': 'الصور',
    'Add clear photos of your vehicle (with its plate) and of your license.':
        'أضف صورا واضحة لمركبتك (مع لوحة الترقيم) ولرخصتك.',
    'Add clear photos of your store: the front with its sign, and the inside.':
        'أضف صورا واضحة لمحلك: الواجهة مع اللافتة، والداخل.',
    'Add photos': 'إضافة صور',
    'Sending…': 'جار الإرسال…',
    'Enter your real name.': 'أدخل اسمك الحقيقي.',
    'Enter your vehicle type and license number.':
        'أدخل نوع مركبتك ورقم رخصتك.',
    'This phone number is banned.': 'رقم الهاتف هذا محظور.',
    'This account is permanently banned on Snako. If you think this is a mistake, contact deen@enginex.ink.':
        'هذا الحساب محظور نهائيا في سناكو. إذا كنت تظن أن هذا خطأ، تواصل معنا على deen@enginex.ink.',
    'Your account is blocked': 'تم إيقاف حسابك',
    'Snako stopped your account because some of your information is wrong or not real. Contact us at hello@enginex.ink to correct it.':
        'أوقف سناكو حسابك لأن بعض معلوماتك غير صحيحة أو غير حقيقية. تواصل معنا على hello@enginex.ink لتصحيحها.',
    'Welcome to Snako Partner': 'مرحبا بك في سناكو شريك',
    'Watch this short video to see how to create your Snako Partner account step by step.':
        'شاهد هذا الفيديو القصير لتعرف كيف تنشئ حساب سناكو شريك خطوة بخطوة.',
    'Watch the video': 'شاهد الفيديو',
    'A new version of Snako is available.': 'نسخة جديدة من سناكو متوفرة.',
    'Later': 'لاحقا',
    'Notifications are blocked for Snako in your browser or device settings. Allow them there, then retry.':
        'الإشعارات محظورة لسناكو في إعدادات المتصفح أو الجهاز. فعّلها هناك ثم أعد المحاولة.',
    'Snako could not enable notifications on this device. Check the app or browser settings and retry.':
        'تعذر على سناكو تفعيل الإشعارات على هذا الجهاز. تحقق من إعدادات التطبيق أو المتصفح وأعد المحاولة.',
    'Location access is required. Allow it in your browser or device settings, then retry.':
        'الوصول إلى الموقع مطلوب. فعّله في إعدادات المتصفح أو الجهاز ثم أعد المحاولة.',
    'Snako could not save setup. Check your connection and retry.':
        'تعذر حفظ الإعداد. تحقق من اتصالك وأعد المحاولة.',
    'Set up Snako': 'إعداد سناكو',
    'Allow Snako to work on this device': 'اسمح لسناكو بالعمل على هذا الجهاز',
    'Snako needs notifications for your orders and location for delivery. The app works only after you allow both.':
        'يحتاج سناكو إلى الإشعارات من أجل طلباتك وإلى الموقع من أجل التوصيل. لا يعمل التطبيق إلا بعد السماح بالاثنين.',
    'Location': 'الموقع',
    'Allowed on this device': 'مسموح على هذا الجهاز',
    'Please wait…': 'يرجى الانتظار…',
    'Allow': 'سماح',
    'Saving…': 'جار الحفظ…',
    'Continue to Snako': 'متابعة إلى سناكو',
    'Test the Snako order sound': 'جرّب صوت طلبات سناكو',
    'New order!': 'طلب جديد!',
    '{count} new orders!': '{count} طلبات جديدة!',
    'Tap anywhere to turn on the order sound.':
        'اضغط في أي مكان لتفعيل صوت الطلبات.',
    'Answer before the timer ends, or Snako cancels the order and counts a missed order.':
        'أجب قبل انتهاء الوقت، وإلا يلغي سناكو الطلب ويحسبه طلبا فائتا.',
    'Accept order': 'قبول الطلب',
    'Decline this order?': 'رفض هذا الطلب؟',
    'The customer will be told that you cannot take it.':
        'سيتم إخبار الزبون أنك لا تستطيع تلبيته.',
    'Back': 'رجوع',
    'Could not update the order. Try again.':
        'تعذر تحديث الطلب. حاول مرة أخرى.',
    'Store temporarily closed': 'المحل مغلق مؤقتا',
    'Reopens after': 'يعاد الفتح بعد',
    'Opening hours': 'أوقات العمل',
    'Save opening hours': 'حفظ أوقات العمل',
    'Open and close automatically': 'الفتح والإغلاق تلقائيا',
    'Snako opens your store at the opening time and closes it at the closing time, every day (Algeria time).':
        'يفتح سناكو محلك في وقت الفتح ويغلقه في وقت الإغلاق كل يوم (بتوقيت الجزائر).',
    'A closing time earlier than the opening time runs past midnight, for example 18:00 to 02:00.':
        'إذا كان وقت الإغلاق قبل وقت الفتح فإن الدوام يمتد بعد منتصف الليل، مثلا من 18:00 إلى 02:00.',
    'Copied {day} to every day': 'تم نسخ {day} إلى كل الأيام',
    'Open at least one day, or turn off automatic opening.':
        'افتح يوما واحدا على الأقل، أو أوقف الفتح التلقائي.',
    'Opening hours saved': 'تم حفظ أوقات العمل',
    // Cashier mode (Mode Caisse)
    'Cashier mode': 'وضع الكاشير',
    'DA': 'دج',
    'New Snako order': 'طلب سناكو جديد',
    'Leave cashier mode': 'الخروج من وضع الكاشير',
    'Till': 'الكاشير',
    'No internet: orders are kept on this device and sent when it is back.':
        'لا يوجد إنترنت: الطلبات محفوظة في الجهاز وتُرسل عند عودته.',
    'Sold out. Press and hold to put it back on sale.':
        'نفذ. اضغط مطولا لإرجاعه للبيع.',
    'Back on sale': 'إرجاعه للبيع',
    'Sold out (نفذ): hide it from Snako too': 'نفذ: إخفاؤه من سناكو أيضا',
    'Add your dishes in Menu first: the till uses the same menu as Snako.':
        'أضف أطباقك في القائمة أولا: الكاشير يستعمل نفس قائمة سناكو.',
    'Sold out': 'نفذ',
    'Undo': 'تراجع',
    'Finish or clear this ticket first.': 'أكمل هذه الطلبية أو امسحها أولا.',
    'Give back': 'رجّع',
    'To pay later': 'يخلص من بعد',
    'Change to give': 'الباقي',
    'alf': 'ألف',
    'Collect the difference': 'خلص الفرق',
    'Save changes': 'حفظ التعديل',
    'Changing': 'تعديل',
    'New order': 'طلبية جديدة',
    'Stop': 'إلغاء التعديل',
    'Clear': 'مسح',
    'Ticket cleared': 'تم مسح الطلبية',
    'Takeaway': 'إمبورتي',
    'Eat in': 'سور بلاص',
    'Tap the dishes to add them.': 'اضغط على الأطباق لإضافتها.',
    'Removed': 'تم الحذف',
    'Already paid': 'مدفوع',
    'Pay later (table)': 'خلاص من بعد (طاولة)',
    'New': 'جديد',
    'Exact': 'المبلغ بالضبط',
    'The customer gives:': 'الزبون يعطي:',
    'To prepare:': 'للتحضير:',
    'No orders waiting.': 'لا توجد طلبات في الانتظار.',
    'Handed over': 'تم التسليم',
    'Waiting for the driver': 'في انتظار السائق',
    'Delivery': 'توصيل',
    'min': 'د',
    'Change this order': 'تعديل هذه الطلبية',
    'Tap here to turn on the order sound.': 'اضغط هنا لتشغيل صوت الطلبات.',
    'items': 'أطباق',
    'Work mode & hours': 'طريقة العمل والأوقات',
    'Save work mode': 'حفظ طريقة العمل',
    'Work mode saved': 'تم حفظ طريقة العمل',
    'Manual': 'يدوي',
    'You go online and offline yourself with the switch on the dashboard. You stay online until you switch off.':
        'تشغّل وتوقف العمل بنفسك من الزر في لوحة التحكم. تبقى متصلا حتى توقفه.',
    'Snako puts you online during your work hours and offline outside them (Algeria time). You can still switch online or offline by hand; that lasts until your next shift starts or ends.':
        'يجعلك سناكو متصلا خلال أوقات عملك وغير متصل خارجها (بتوقيت الجزائر). يمكنك دائما التشغيل أو الإيقاف يدويا، ويبقى ذلك حتى بداية أو نهاية دوامك التالي.',
    'Work hours': 'أوقات الدوام',
    'Starts at': 'يبدأ على',
    'Ends at': 'ينتهي على',
    'Working': 'يوم عمل',
    'Day off': 'يوم راحة',
    'An end time earlier than the start time runs past midnight, for example 18:00 to 02:00.':
        'إذا كان وقت النهاية قبل وقت البداية فإن الدوام يمتد بعد منتصف الليل، مثلا من 18:00 إلى 02:00.',
    'While you are on a delivery your status does not change; it follows your work mode after the delivery.':
        'أثناء التوصيل لا تتغير حالتك؛ تتبع طريقة عملك بعد انتهاء التوصيل.',
    'Choose at least one working day.': 'اختر يوم عمل واحدا على الأقل.',
    'Manual: online until you switch off': 'يدوي: متصل حتى توقف',
    'Manual: offline until you switch on': 'يدوي: غير متصل حتى تشغّل',
    'Online by hand until {time}': 'متصل يدويا حتى {time}',
    'Offline by hand until {time}': 'غير متصل يدويا حتى {time}',
    'Scheduled: online all week': 'مبرمج: متصل طوال الأسبوع',
    'Scheduled: no work hours': 'مبرمج: لا توجد أوقات دوام',
    'Scheduled: online until {time}': 'مبرمج: متصل حتى {time}',
    'Scheduled: next shift {time}': 'مبرمج: الدوام القادم {time}',
    'Could not save: {error}': 'تعذر الحفظ: {error}',
    'today': 'اليوم',
    'Copy to all days': 'نسخ إلى كل الأيام',
    'Opens at': 'يفتح على',
    'Closes at': 'يغلق على',
    'Saturday': 'السبت',
    'Sunday': 'الأحد',
    'Monday': 'الإثنين',
    'Tuesday': 'الثلاثاء',
    'Wednesday': 'الأربعاء',
    'Thursday': 'الخميس',
    'Friday': 'الجمعة',
    'Close the store now?': 'إغلاق المحل الآن؟',
    'Customers will not be able to order until you reopen. Your opening hours are paused meanwhile.':
        'لن يتمكن الزبائن من الطلب حتى تعيد الفتح. يتم إيقاف أوقات العمل خلال ذلك.',
    'Close now': 'أغلق الآن',
    'Could not change the store status. Try again.':
        'تعذر تغيير حالة المحل. حاول مرة أخرى.',
    'Closed by you until you reopen': 'مغلق من طرفك حتى تعيد الفتح',
    'Opening hours not set: you open and close by hand':
        'أوقات العمل غير محددة: تفتح وتغلق يدويا',
    'Open now, closes at {time}': 'مفتوح الآن، يغلق على {time}',
    'Closed all week': 'مغلق طوال الأسبوع',
    'Closed now, opens {day} at {time}': 'مغلق الآن، يفتح {day} على {time}',
    'Reopen': 'إعادة الفتح',
    'Emergency close': 'إغلاق طارئ',
    'Set the days and times your store opens': 'حدد أيام وأوقات فتح محلك',
    'Opens {day} at {time}': 'يفتح {day} على {time}',
    'Set your shop on the map': 'حدد موقع محلك على الخريطة',
    'Drivers and customers cannot find your shop yet. Tap here and choose your address on Google Maps.':
        'لا يستطيع السائقون والزبائن العثور على محلك بعد. اضغط هنا واختر عنوانك على خرائط Google.',
    'Share': 'مشاركة',
    'Scan with a phone camera': 'امسحه بكاميرا الهاتف',
    'Copy': 'نسخ',
    'More apps': 'تطبيقات أخرى',
    'Link copied. Paste it in {app}.': 'تم نسخ الرابط. الصقه في {app}.',
    'Copy the link above, then paste it in {app}.':
        'انسخ الرابط أعلاه ثم الصقه في {app}.',
    'Could not open {app}': 'تعذر فتح {app}',
    'Snako app QR codes': 'رموز QR لتطبيقات سناكو',
    'Show QR codes': 'عرض رموز QR',
    'One code per app, for quick scanning': 'رمز لكل تطبيق للمسح السريع',
    'Press and hold the link to copy it': 'اضغط مطولا على الرابط لنسخه',
    'Choose address': 'اختر العنوان',
    'Address search is unavailable. Check your connection.':
        'البحث عن العنوان غير متاح. تحقق من اتصالك.',
    'Could not load this address. Try another one.':
        'تعذر تحميل هذا العنوان. جرّب عنوانا آخر.',
    'Location is off. Turn it on in your browser or phone settings.':
        'الموقع متوقف. فعّله من إعدادات المتصفح أو الهاتف.',
    'Search for your address or tap the map to place the pin.':
        'ابحث عن عنوانك أو اضغط على الخريطة لوضع الدبوس.',
    'Give this address a name, like Home or Work.':
        'أعط هذا العنوان اسما، مثل المنزل أو العمل.',
    'Search on Google Maps': 'ابحث في خرائط Google',
    'Use my current location': 'استخدام موقعي الحالي',
    'Address (add building, floor or landmark)':
        'العنوان (أضف العمارة أو الطابق أو معلما قريبا)',
    'Confirm address': 'تأكيد العنوان',
    'Tap to choose on Google Maps': 'اضغط للاختيار على خرائط Google',
    'Live location is not available for this order.':
        'الموقع المباشر غير متاح لهذا الطلب.',
    'On the way to the customer': 'في الطريق إلى الزبون',
    'On the way to the store': 'في الطريق إلى المحل',
    'Track driver': 'تتبع السائق',
    'Store': 'المحل',
    'Waiting for the driver\'s location...': 'في انتظار موقع السائق...',
    'Arrives in {eta}': 'يصل خلال {eta}',
    'Updated just now': 'محدّث الآن',
    'Updated {minutes} min ago': 'محدّث منذ {minutes} دقيقة',
    'Confirm pickup': 'تأكيد الاستلام',
    'Confirm delivery': 'تأكيد التسليم',
    'Confirm that the driver has taken this order?':
        'هل تؤكد أن السائق استلم هذا الطلب؟',
    'Confirm that you received your order?': 'هل تؤكد أنك استلمت طلبك؟',
    'Confirm': 'تأكيد',
    'Pickup code': 'رمز الاستلام',
    'Delivery code': 'رمز التسليم',
    'The driver scans this code when taking the order.':
        'يمسح السائق هذا الرمز عند استلام الطلب.',
    'Show this to your driver only when you have your food.':
        'أظهره للسائق فقط عندما يكون طعامك بين يديك.',
    'Never share this code by phone or message.':
        'لا تشارك هذا الرمز أبدا عبر الهاتف أو الرسائل.',
    'The driver has the order': 'السائق استلم الطلب',
    'I received my order': 'استلمت طلبي',
    'Order picked up': 'تم استلام الطلب',
    'Show my delivery code': 'عرض رمز التسليم',
    'This QR code is not for this order.': 'رمز QR هذا لا يخص هذا الطلب.',
    'Enter the 6-digit code.': 'أدخل الرمز المكون من 6 أرقام.',
    'Confirm without a code': 'التأكيد بدون رمز',
    'Use this only if the code cannot be shown. Snako will review this order.':
        'استخدم هذا فقط إذا تعذر إظهار الرمز. سيراجع سناكو هذا الطلب.',
    'Reason': 'السبب',
    'e.g. customer phone is off': 'مثلا: هاتف الزبون مغلق',
    'Explain why there is no code.': 'اشرح سبب عدم وجود الرمز.',
    'Scan pickup code': 'امسح رمز الاستلام',
    'Scan delivery code': 'امسح رمز التسليم',
    'Ask the store to open the order and tap "Pickup code", then scan it.':
        'اطلب من المحل فتح الطلب والضغط على «رمز الاستلام» ثم امسحه.',
    'Ask the customer to tap "Show my delivery code" in the Snako app, then scan it.':
        'اطلب من الزبون الضغط على «عرض رمز التسليم» في تطبيق سناكو ثم امسحه.',
    'Camera is not available. Type the code below.':
        'الكاميرا غير متاحة. اكتب الرمز أدناه.',
    'Hide camera': 'إخفاء الكاميرا',
    'Scan with camera': 'المسح بالكاميرا',
    'Or type the 6-digit code': 'أو اكتب الرمز المكون من 6 أرقام',
    'No code? Confirm without it': 'لا يوجد رمز؟ أكّد بدونه',
    'Outside deliveries': 'توصيلات خارج سناكو',
    'New delivery': 'توصيل جديد',
    'Delivering for a store or customer not on Snako? Create a delivery here. At the store, show the pickup QR code; at the door, show the delivery QR code. They scan it with their phone camera to confirm, and get a link to join Snako.':
        'توصّل لمحل أو زبون غير مسجل في سناكو؟ أنشئ توصيلا هنا. في المحل أظهر رمز QR للاستلام، وعند الباب أظهر رمز QR للتسليم. يمسحونه بكاميرا الهاتف للتأكيد ويحصلون على رابط للانضمام إلى سناكو.',
    'No outside deliveries yet.': 'لا توجد توصيلات خارجية بعد.',
    'Picked up': 'تم الاستلام',
    'Waiting for pickup': 'في انتظار الاستلام',
    'Store name': 'اسم المحل',
    'Customer name (optional)': 'اسم الزبون (اختياري)',
    'Note (optional)': 'ملاحظة (اختيارية)',
    'Create': 'إنشاء',
    'Pickup (store)': 'الاستلام (المحل)',
    'Delivery (customer)': 'التسليم (الزبون)',
    'The store scans this with its phone camera to confirm it handed you the order.':
        'يمسح المحل هذا الرمز بكاميرا الهاتف لتأكيد تسليمك الطلب.',
    'The customer scans this with their phone camera to confirm they received the order.':
        'يمسح الزبون هذا الرمز بكاميرا الهاتف لتأكيد استلامه الطلب.',
    'QR proof for stores and customers not on Snako':
        'إثبات بـ QR للمحلات والزبائن غير المسجلين في سناكو',
    'Legal': 'قانوني',
    'By creating an account you accept the': 'بإنشاء حساب فإنك تقبل',
    'and the': 'و',
    'November 2026': 'نوفمبر 2026',
    'Web, Android & iOS': 'الويب وأندرويد وiOS',
    'When the driver arrives, tap "Pickup code" on the order and let the driver scan it. You can also tap "The driver has the order" to confirm yourself.':
        'عند وصول السائق، اضغط على «رمز الاستلام» في الطلب ودعه يمسحه. يمكنك أيضا الضغط على «السائق استلم الطلب» للتأكيد بنفسك.',
    'Link copied': 'تم نسخ الرابط',
    'Public profile unavailable': 'الملف الشخصي العام غير متاح',
    'Public restaurant page unavailable': 'صفحة المطعم العامة غير متاحة',
    'Public dish page unavailable': 'صفحة الطبق العامة غير متاحة',
    'Driver profile': 'ملف السائق',
    'Vehicle': 'المركبة',
    'Verified driver': 'سائق معتمد',
    'Rating': 'التقييم',
    'Deliveries': 'عمليات التوصيل',
    'Explore Snako': 'استكشف سنَكو',
    'View restaurant': 'عرض المطعم',
    'View {name} on Snako': 'اعرض ملف {name} على سنَكو',
    'Try {dish} on Snako': 'جرّب {dish} على سنَكو',
    'Choose an app to share': 'اختر التطبيق الذي تريد مشاركته',
    'Customer app': 'تطبيق العملاء',
    'Driver app': 'تطبيق السائق',
    'Restaurant app': 'تطبيق المطاعم',
    'Customer-app shares are free. Only driver and restaurant app links shared by enrolled affiliates count.':
        'مشاركة تطبيق العملاء مجانية. تُحتسب فقط روابط تطبيقي السائق والمطاعم التي يشاركها المسجلون في البرنامج.',
    'Affiliate Program': 'برنامج التسويق بالعمولة',
    'Join for free and share driver or restaurant registration links. Approved driver and restaurant accounts count once. Customer-app shares are free and do not count.':
        'انضم مجانًا وشارك روابط التسجيل للسائقين أو المطاعم. يُحتسب كل حساب سائق أو مطعم بعد الموافقة مرة واحدة. مشاركة تطبيق العملاء مجانية ولا تُحتسب.',
    'When subscriptions launch, commission is 40% of collected monthly subscription payments for up to 18 months, starting with the first paid month. Cancelled months earn nothing; refunds are deducted from the next payout. Payouts are handled outside the app.':
        'عند إطلاق الاشتراكات، تبلغ العمولة ٤٠٪ من الاشتراكات الشهرية المحصلة لمدة تصل إلى ١٨ شهرًا، بدءًا من أول شهر مدفوع. لا تُحتسب عمولة عن الأشهر الملغاة، وتُخصم المبالغ المستردة من الدفعة التالية. تُصرف الأرباح خارج التطبيق.',
    'Commission payouts are not active yet. Your approved referrals are being counted.':
        'لم تبدأ عمولات الدفع بعد. يجري احتساب الإحالات الموافق عليها.',
    'Join the program': 'انضم إلى البرنامج',
    'Successful registrations': 'التسجيلات الناجحة',
    'Pending approvals': 'بانتظار الموافقة',
    'Drivers': 'السائقون',
    'Affiliate place {number} of 1,000': 'المشارك رقم {number} من أصل ١٬٠٠٠',
    'Share an invite': 'مشاركة دعوة',
    'Could not load affiliate details: {error}':
        'تعذر تحميل بيانات البرنامج: {error}',
    'The first 1,000 affiliate places have been filled.':
        'اكتمل العدد الأقصى للمشاركين في البرنامج وهو ١٬٠٠٠.',
    'Only customer and driver accounts can join the affiliate program.':
        'يمكن لحسابات العملاء والسائقين فقط الانضمام إلى برنامج التسويق بالعمولة.',
    'Join Snako': 'انضم إلى سنَكو',
    'Discover {name} on Snako': 'اكتشف {name} على سنَكو',
    'Try {dish} from {restaurant} on Snako':
        'جرّب {dish} من {restaurant} على سنَكو',
    'Could not share link: {error}': 'تعذرت مشاركة الرابط: {error}',
    'Order Management': 'إدارة الطلبات',
    'No Orders Yet': 'لا توجد طلبات بعد',
    'Customer orders will appear here when they place orders':
        'ستظهر طلبات العملاء هنا عند تقديمها',
    '{count} item(s) - {amount}': '{count} من الأصناف - {amount}',
    'Finding available drivers...': 'جارٍ البحث عن سائقين متاحين...',
    'There are currently no available drivers. Please try again later.':
        'لا يوجد سائقون متاحون حاليًا. يرجى المحاولة لاحقًا.',
    'Available Drivers': 'السائقون المتاحون',
    'No drivers available': 'لا يوجد سائقون متاحون',
    'All drivers are currently busy or offline':
        'جميع السائقين مشغولون أو غير متصلين حاليًا',
    'Assign {name} to Order #{id}?': 'هل تريد تعيين {name} للطلب رقم {id}؟',
    'Driver {name} assigned to order': 'تم تعيين السائق {name} للطلب',
    'Mark Order #{id} as picked up?': 'هل تريد تأكيد استلام الطلب رقم {id}؟',
    'Cancel order': 'إلغاء الطلب',
    'Assign': 'تعيين',
    'Select': 'اختيار',
    'Driver Assigned': 'تم تعيين السائق',
    '{count} selected': 'تم تحديد {count}',
    'Error loading orders': 'حدث خطأ أثناء تحميل الطلبات',
    'No Active Orders': 'لا توجد طلبات نشطة',
    'Active orders (pending, confirmed, preparing, ready) will appear here':
        'ستظهر هنا الطلبات النشطة (قيد الانتظار، مؤكدة، قيد التحضير، وجاهزة)',
    'No driver assigned - needs reassignment':
        'لم يتم تعيين سائق - يلزم إعادة التعيين',
    'Assign to Driver': 'تعيين إلى سائق',
    'Assign a different driver': 'تعيين سائق آخر',
    'Assign Driver (Reassign)': 'تعيين سائق (إعادة التعيين)',
    'Start preparing': 'بدء التحضير',
    'Ready for pickup': 'جاهز للاستلام',
    'Order Items:': 'أصناف الطلب:',
    'Find & Assign Driver': 'البحث عن سائق وتعيينه',
    'Finding nearest available driver...': 'جارٍ البحث عن أقرب سائق متاح...',
    'Error finding drivers: {error}':
        'حدث خطأ أثناء البحث عن السائقين: {error}',
    'No Available Drivers': 'لا يوجد سائقون متاحون',
    'There are currently no active drivers available. Please try again later.':
        'لا يوجد سائقون نشطون متاحون حاليًا. يرجى المحاولة لاحقًا.',
    'Assign {name} to this order?': 'هل تريد تعيين {name} لهذا الطلب؟',
    'Driver will receive:': 'سيتلقى السائق:',
    '• Order details': '• تفاصيل الطلب',
    '• Restaurant address': '• عنوان المطعم',
    '• Customer address': '• عنوان العميل',
    '• Navigation instructions': '• تعليمات التنقل',
    'Sent to {name}. Waiting for them to accept.':
        'تم الإرسال إلى {name}. بانتظار قبوله.',
    'Error assigning driver: {error}': 'حدث خطأ أثناء تعيين السائق: {error}',
    'Mark Order Picked Up': 'تأكيد استلام الطلب',
    'Confirm that Order #{id} has been picked up by the driver?':
        'هل تؤكد أن السائق استلم الطلب رقم {id}؟',
    'Mark Picked Up': 'تأكيد الاستلام',
    'Order marked as picked up': 'تم تأكيد استلام الطلب',
    'Error updating order: {error}': 'حدث خطأ أثناء تحديث الطلب: {error}',
    'Cancel this order? The customer and driver will see it as cancelled.':
        'هل تريد إلغاء هذا الطلب؟ سيظهر للعميل والسائق أنه ملغى.',
    'Keep order': 'الاحتفاظ بالطلب',
    'Delete Selected Orders': 'حذف الطلبات المحددة',
    'Could not update the order: {error}': 'تعذر تحديث الطلب: {error}',
    'Failed to delete orders: {error}': 'تعذر حذف الطلبات: {error}',
    'Error deleting orders: {error}': 'حدث خطأ أثناء حذف الطلبات: {error}',
    'Welcome back!': 'مرحبًا بعودتك!',
    'Order Status Overview': 'نظرة عامة على حالة الطلبات',
    'Total Orders Today': 'إجمالي طلبات اليوم',
    'Quick Actions': 'إجراءات سريعة',
    'View Orders': 'عرض الطلبات',
    'Manage Menu': 'إدارة القائمة',
    'Recent Orders': 'الطلبات الأخيرة',
    'Error loading orders: {error}': 'تعذر تحميل الطلبات: {error}',
    'Restaurant not found': 'لم يتم العثور على المطعم',
    'Open for orders': 'مفتوح لاستقبال الطلبات',
    'Overview': 'نظرة عامة',
    'Total Orders': 'إجمالي الطلبات',
    'Menu Items': 'أصناف القائمة',
    '{count} items • {amount}': '{count} أصناف • {amount}',
    'No Driver': 'لا يوجد سائق',
    'Hide All Orders': 'إخفاء جميع الطلبات',
    'Are you sure you want to hide all {count} order(s) from the dashboard?':
        'هل أنت متأكد من إخفاء {count} طلب من لوحة التحكم؟',
    'Note:': 'ملاحظة:',
    '• Orders will be hidden from the dashboard view\n'
            '• All orders remain in the database\n'
            '• Analytics and business data are completely preserved\n'
            '• You can view hidden orders in the Orders tab':
        '• سيتم إخفاء الطلبات من لوحة التحكم\n'
        '• ستبقى جميع الطلبات في قاعدة البيانات\n'
        '• ستُحفظ بيانات التحليلات والأعمال بالكامل\n'
        '• يمكنك عرض الطلبات المخفية في تبويب الطلبات',
    'Hide All': 'إخفاء الكل',
    'All orders hidden from dashboard. Analytics are preserved.':
        'تم إخفاء جميع الطلبات من لوحة التحكم مع الحفاظ على التحليلات.',
    'Failed to hide orders: {error}': 'تعذر إخفاء الطلبات: {error}',
    'Restaurant is OPEN': 'المطعم مفتوح',
    'Restaurant is CLOSED': 'المطعم مغلق',
    'Toggle restaurant status:': 'تبديل حالة المطعم:',
    'Open Status Information': 'معلومات حالة الفتح',
    'Closed Status Information': 'معلومات حالة الإغلاق',
    'Customers can browse your menu': 'يمكن للعملاء تصفح قائمتك',
    'All menu items are visible to customers':
        'جميع أصناف القائمة ظاهرة للعملاء',
    'Customers can place orders': 'يمكن للعملاء تقديم الطلبات',
    'Orders will be sent to your restaurant app':
        'ستُرسل الطلبات إلى تطبيق مطعمك',
    'You will receive notifications': 'ستتلقى الإشعارات',
    'New orders will trigger notifications':
        'ستؤدي الطلبات الجديدة إلى إرسال إشعارات',
    'Drivers can accept deliveries': 'يمكن للسائقين قبول طلبات التوصيل',
    'Your orders will appear in driver app': 'ستظهر طلباتك في تطبيق السائق',
    'Menu items are hidden': 'أصناف القائمة مخفية',
    'Customers cannot see your menu items': 'لا يمكن للعملاء رؤية أصناف قائمتك',
    'No new orders accepted': 'لن يتم قبول طلبات جديدة',
    'Customers cannot place orders': 'لا يمكن للعملاء تقديم الطلبات',
    'Existing orders continue': 'ستستمر الطلبات الحالية',
    'Orders already placed will be processed':
        'ستتم معالجة الطلبات المقدمة بالفعل',
    'Drivers cannot accept new deliveries':
        'لا يمكن للسائقين قبول طلبات توصيل جديدة',
    'Only existing orders will be delivered': 'سيتم توصيل الطلبات الحالية فقط',
    'Menu Items Status': 'حالة أصناف القائمة',
    'Total Items': 'إجمالي الأصناف',
    'Warning: No menu items are available. Customers cannot place orders.':
        'تحذير: لا توجد أصناف متاحة في القائمة. لا يمكن للعملاء تقديم الطلبات.',
    'Restaurant is now OPEN for orders': 'المطعم مفتوح الآن لاستقبال الطلبات',
    'Restaurant is now CLOSED for orders': 'المطعم مغلق الآن أمام الطلبات',
    'Failed to update restaurant status': 'تعذر تحديث حالة المطعم',
    'Failed to update restaurant status: {error}':
        'تعذر تحديث حالة المطعم: {error}',
    'Error loading analytics': 'تعذر تحميل التحليلات',
    'Today': 'اليوم',
    'This Week': 'هذا الأسبوع',
    'This Month': 'هذا الشهر',
    'orders': 'طلبات',
    'Order Status Distribution': 'توزيع حالات الطلبات',
    'Revenue Breakdown': 'تفصيل الإيرادات',
    'Total Revenue': 'إجمالي الإيرادات',
    'Top Selling Items': 'الأصناف الأكثر مبيعًا',
    'No items sold yet': 'لم يتم بيع أي أصناف بعد',
    '{count} sold': 'تم بيع {count}',
    'Driver profile not found': 'لم يتم العثور على ملف السائق',
    'Today\'s Stats': 'إحصائيات اليوم',
    'Active Orders': 'الطلبات النشطة',
    'Today\'s Completed': 'طلبات مكتملة اليوم',
    'Today\'s Earnings': 'أرباح اليوم',
    'Accepted orders will appear here': 'ستظهر الطلبات المقبولة هنا',
    'Available for orders': 'متاح لاستلام الطلبات',
    'On delivery': 'في طريق التوصيل',
    'Search restaurants or food...': 'ابحث عن مطاعم أو أطعمة...',
    'Your Location': 'موقعك',
    'Delivery address': 'عنوان التوصيل',
    'Pickup location': 'موقع الاستلام',
    'Driver': 'السائق',
    'On the way': 'في الطريق',
    'Driver position': 'موقع السائق',
    'Restaurant - Pickup': 'المطعم - الاستلام',
    'Pick up order here': 'استلم الطلب هنا',
    'Driver on the way': 'السائق في الطريق',
    'Moving at {speed} km/h': 'يتحرك بسرعة {speed} كم/ساعة',
    '{direction} • {speed} km/h': '{direction} • {speed} كم/ساعة',
    'Driver stopped': 'السائق متوقف',
    'N': 'شمال',
    'NE': 'شمال شرق',
    'E': 'شرق',
    'SE': 'جنوب شرق',
    'S': 'جنوب',
    'SW': 'جنوب غرب',
    'W': 'غرب',
    'NW': 'شمال غرب',
    'Query Test Results': 'نتائج اختبار الاستعلام',
    'Total orders: {count}': 'إجمالي الطلبات: {count}',
    'Unassigned orders: {count}': 'الطلبات غير المعينة: {count}',
    'Check console for details': 'راجع وحدة التحكم للاطلاع على التفاصيل',
    'Test error: {error}': 'خطأ في الاختبار: {error}',
    '• Orders will be hidden from the dashboard view\n'
            '• All orders remain in the database\n'
            '• Analytics and business data are completely preserved\n'
            '• You can view hidden orders in the My Orders tab':
        '• سيتم إخفاء الطلبات من لوحة التحكم\n'
        '• ستبقى جميع الطلبات في قاعدة البيانات\n'
        '• ستُحفظ بيانات التحليلات والأعمال بالكامل\n'
        '• يمكنك عرض الطلبات المخفية في تبويب طلباتي',
    'This Month Orders': 'طلبات هذا الشهر',
    'Total Earnings': 'إجمالي الأرباح',
    'Recent Earnings': 'الأرباح الأخيرة',
    'No earnings yet': 'لا توجد أرباح بعد',
    'Completed orders will show your earnings here':
        'ستظهر أرباح الطلبات المكتملة هنا',
    'Delivered on {date}': 'تم التوصيل في {date}',
    'Your driver account is awaiting approval':
        'حساب السائق الخاص بك بانتظار الموافقة',
    'You can sign in, but delivery, order, and location features '
            'will remain unavailable until an operator approves your account.':
        'يمكنك تسجيل الدخول، لكن ميزات التوصيل والطلبات والموقع '
        'ستظل غير متاحة حتى يوافق أحد المسؤولين على حسابك.',
    'Recent orders (including completed) will appear here':
        'ستظهر هنا الطلبات الأخيرة، بما فيها المكتملة',
    'Unknown Customer': 'عميل غير معروف',
    'This action cannot be undone.': 'لا يمكن التراجع عن هذا الإجراء.',
    'Error deleting order: {error}': 'حدث خطأ أثناء حذف الطلب: {error}',
    'Delivery Fee Management': 'إدارة رسوم التوصيل',
    'No menu items found': 'لم يتم العثور على عناصر في القائمة',
    'Add menu items to manage delivery fees':
        'أضف عناصر إلى القائمة لإدارة رسوم التوصيل',
    'Search menu items...': 'البحث في عناصر القائمة...',
    'Category': 'الفئة',
    'Sort by': 'ترتيب حسب',
    'Price: {amount}': 'السعر: {amount}',
    'Current: {amount}': 'الحالي: {amount}',
    'Current delivery fee: {fee}': 'رسوم التوصيل الحالية: {fee}',
    'Set Delivery Fee for {name}': 'تعيين رسوم التوصيل لـ {name}',
    'New Delivery Fee (DZD)': 'رسوم التوصيل الجديدة (دج)',
    'Enter 0 for free delivery, or set a custom fee':
        'أدخل 0 للتوصيل المجاني أو حدد رسومًا مخصصة',
    'Please enter a valid delivery fee': 'يرجى إدخال رسوم توصيل صالحة',
    'Update': 'تحديث',
    'Delivery fee updated to {fee}': 'تم تحديث رسوم التوصيل إلى {fee}',
    'Failed to update delivery fee: {error}':
        'تعذر تحديث رسوم التوصيل: {error}',
    'Unavailable': 'غير متاح',
    'Add your first address to get started with food delivery':
        'أضف عنوانك الأول لبدء استخدام خدمة توصيل الطعام',
    'Edit': 'تعديل',
    'Set Default': 'تعيين كافتراضي',
    'Add New Address': 'إضافة عنوان جديد',
    'Address Title (e.g., Home, Work)': 'اسم العنوان (مثل المنزل أو العمل)',
    'Address Title': 'اسم العنوان',
    'Full Address': 'العنوان الكامل',
    'Add': 'إضافة',
    'Address added successfully!': 'تمت إضافة العنوان بنجاح!',
    'Edit Address': 'تعديل العنوان',
    'Address updated successfully!': 'تم تحديث العنوان بنجاح!',
    '{title} set as default address': 'تم تعيين {title} كعنوان افتراضي',
    'Delete Address': 'حذف العنوان',
    'Are you sure you want to delete "{title}"?':
        'هل أنت متأكد من حذف "{title}"؟',
    'Delete': 'حذف',
    '{title} deleted': 'تم حذف {title}',
    'Available Orders': 'الطلبات المتاحة',
    'Refresh orders': 'تحديث الطلبات',
    'Loading available orders...': 'جارٍ تحميل الطلبات المتاحة...',
    'No available orders': 'لا توجد طلبات متاحة',
    'New orders will appear here as stores send them.':
        'ستظهر الطلبات الجديدة هنا عند إرسالها من المطاعم.',
    'Order #{id}': 'الطلب رقم {id}',
    'Offered to you': 'معروض عليك',
    'Available': 'متاح',
    'From: {name}': 'من: {name}',
    'To: {name}': 'إلى: {name}',
    '{count} items': '{count} أصناف',
    'Total: {amount}': 'الإجمالي: {amount}',
    'Delivery Fee: {amount}': 'رسوم التوصيل: {amount}',
    'Details': 'التفاصيل',
    'Decline': 'رفض',
    'Accept': 'قبول',
    'Order accepted. You will find it in My Orders.':
        'تم قبول الطلب. ستجده في طلباتي.',
    'Declined. The store will offer it to another driver.':
        'تم الرفض. سيعرض المطعم الطلب على سائق آخر.',
    'Active': 'النشطة',
    'Completed': 'المكتملة',
    'All': 'الكل',
    'Refresh Orders': 'تحديث الطلبات',
    'No orders': 'لا توجد طلبات',
    'Your accepted orders will appear here': 'ستظهر طلباتك المقبولة هنا',
    'Navigate': 'التنقل',
    'Delete Order': 'حذف الطلب',
    'Cannot delete active order': 'لا يمكن حذف طلب نشط',
    'Pickup': 'استلام',
    'Preparing...': 'جارٍ التحضير...',
    'Deliver': 'توصيل',
    'Order picked up successfully!': 'تم استلام الطلب بنجاح!',
    'Order delivered successfully!': 'تم توصيل الطلب بنجاح!',
    'Add Menu Item': 'إضافة صنف للقائمة',
    'Edit Menu Item': 'تعديل صنف القائمة',
    'Update Menu Item': 'تحديث صنف القائمة',
    'Basic Information': 'المعلومات الأساسية',
    'Item Name *': 'اسم الصنف *',
    'Please enter item name': 'يرجى إدخال اسم الصنف',
    'Description *': 'الوصف *',
    'Please enter description': 'يرجى إدخال الوصف',
    'Available: ': 'متاح: ',
    'Yes': 'نعم',
    'No': 'لا',
    'Pricing & Delivery': 'السعر والتوصيل',
    'Price (DZD) *': 'السعر (دج) *',
    'Please enter price': 'يرجى إدخال السعر',
    'Please enter valid price': 'يرجى إدخال سعر صالح',
    'Delivery Fee (DZD)': 'رسوم التوصيل (دج)',
    '0 for free delivery': 'أدخل 0 للتوصيل المجاني',
    'Please enter valid delivery fee': 'يرجى إدخال رسوم توصيل صالحة',
    'Preparation Time (minutes)': 'وقت التحضير (بالدقائق)',
    'Estimated time to prepare': 'الوقت المتوقع للتحضير',
    'Please enter valid preparation time': 'يرجى إدخال وقت تحضير صالح',
    'Please select at least one category': 'يرجى اختيار فئة واحدة على الأقل',
    'Additional Information': 'معلومات إضافية',
    'Allergens (comma separated)': 'مسببات الحساسية (افصل بينها بفواصل)',
    'e.g., nuts, dairy, gluten': 'مثل المكسرات والألبان والغلوتين',
    'Delete Menu Item': 'حذف صنف القائمة',
    'Are you sure you want to delete "{name}"?':
        'هل أنت متأكد من حذف "{name}"؟',
    'Menu item added successfully': 'تمت إضافة الصنف إلى القائمة بنجاح',
    'Menu item updated successfully': 'تم تحديث صنف القائمة بنجاح',
    'Menu item deleted successfully': 'تم حذف صنف القائمة بنجاح',
    'Failed to save menu item': 'تعذر حفظ صنف القائمة',
    'Failed to delete menu item': 'تعذر حذف صنف القائمة',
    'Complete Your Restaurant Setup': 'أكمل إعداد مطعمك',
    'Please provide your restaurant information to start accepting orders':
        'يرجى إدخال معلومات مطعمك لبدء استقبال الطلبات',
    'Please enter restaurant name': 'يرجى إدخال اسم المطعم',
    'Please enter address': 'يرجى إدخال العنوان',
    'Please enter phone number': 'يرجى إدخال رقم الهاتف',
    'Invalid': 'غير صالح',
    'Must be > 0': 'يجب أن تكون القيمة أكبر من 0',
    'Complete Setup': 'إكمال الإعداد',
    'We could not find this address on the map. Add the street and city, e.g. "12 Rue Larbi Ben M\'hidi, Algiers".':
        'تعذر العثور على هذا العنوان على الخريطة. أضف اسم الشارع والمدينة، مثل "12 Rue Larbi Ben M\'hidi, Algiers".',
    'Status: {status}': 'الحالة: {status}',
    'Cannot delete active order. Please complete or cancel it first.':
        'لا يمكن حذف طلب نشط. يرجى إكماله أو إلغاؤه أولاً.',
    'This order has already been deleted.': 'تم حذف هذا الطلب بالفعل.',
    'Are you sure you want to delete this order from your history?':
        'هل أنت متأكد من حذف هذا الطلب من سجلك؟',
    'Important:': 'مهم:',
    '• This order will be removed from your order history\n'
            '• Analytics and earnings data will be preserved\n'
            '• This action cannot be undone':
        '• ستتم إزالة هذا الطلب من سجل طلباتك\n'
        '• ستظل بيانات التحليلات والأرباح محفوظة\n'
        '• لا يمكن التراجع عن هذا الإجراء',
    'Order #{id} deleted successfully': 'تم حذف الطلب رقم {id} بنجاح',
    'Failed to delete order: {error}': 'تعذر حذف الطلب: {error}',
    'Pending': 'قيد الانتظار',
    'Confirmed': 'مؤكد',
    'Preparing': 'قيد التحضير',
    'Ready': 'جاهز',
    'Picked Up': 'تم الاستلام',
    'Delivered': 'تم التوصيل',
    'Cancelled': 'ملغى',
    'Appetizers': 'المقبلات',
    'Main Course': 'الطبق الرئيسي',
    'Burger': 'البرغر',
    'Asian': 'آسيوي',
    'Italian': 'إيطالي',
    'Mexican': 'مكسيكي',
    'Dessert': 'الحلويات',
    'Desserts': 'الحلويات',
    'Beverages': 'المشروبات',
    'Healthy': 'صحي',
    'Fast Food': 'وجبات سريعة',
    'Seafood': 'مأكولات بحرية',
    'Vegetarian': 'نباتي',
    'Vegan': 'نباتي صرف',
    'Other': 'أخرى',
    'Salads': 'السلطات',
    'Soups': 'الشوربات',
    'Pizza': 'البيتزا',
    'Pasta': 'المعكرونة',
    'Burgers': 'البرغر',
    'Sandwiches': 'الشطائر',
    'Item Image': 'صورة الصنف',
    'Tap to add image': 'اضغط لإضافة صورة',
    'Choose Image': 'اختر صورة',
    'Item Name': 'اسم الصنف',
    'Price (DZD)': 'السعر (دج)',
    'Please enter a valid price': 'يرجى إدخال سعر صالح',
    'Price must be greater than 0': 'يجب أن يكون السعر أكبر من 0',
    'Please select a category': 'يرجى اختيار فئة',
    'Availability': 'التوفر',
    'Available for order': 'متاح للطلب',
    'Hidden from customers': 'مخفي عن العملاء',
    'Menu Management': 'إدارة القائمة',
    'No menu items': 'لا توجد أصناف في القائمة',
    'Add your first menu item to get started': 'أضف أول صنف إلى قائمتك للبدء',
    'Hide': 'إخفاء',
    'Show': 'إظهار',
    '{name} deleted': 'تم حذف {name}',
    'My Favorites': 'مفضلتي',
    'Error loading favorites': 'تعذر تحميل المفضلة',
    'Search favorites...': 'ابحث في المفضلة...',
    'No Favorites Yet': 'لا توجد عناصر في المفضلة بعد',
    'No Results Found': 'لم يتم العثور على نتائج',
    'Add some delicious food to your favorites to see them here':
        'أضف أطعمة شهية إلى المفضلة لتظهر هنا',
    'Browse Food': 'تصفح الأطعمة',
    '{minutes} min': '{minutes} دقيقة',
    'Add to Cart': 'أضف إلى السلة',
    'Remove from Favorites': 'إزالة من المفضلة',
    '{name} added to cart': 'تمت إضافة {name} إلى السلة',
    'Are you sure you want to remove "{name}" from your favorites?':
        'هل أنت متأكد من إزالة "{name}" من المفضلة؟',
    'Remove': 'إزالة',
    '{name} removed from favorites': 'تمت إزالة {name} من المفضلة',
    'Order Notifications': 'إشعارات الطلبات',
    'Order Status Updates': 'تحديثات حالة الطلب',
    'Get notified when your order is confirmed, prepared, or delivered':
        'احصل على إشعار عند تأكيد طلبك أو تحضيره أو توصيله',
    'Delivery Tracking': 'تتبع التوصيل',
    'Real-time updates about your delivery driver':
        'تحديثات فورية حول سائق التوصيل',
    'Save Preferences': 'حفظ التفضيلات',
    'Notifications help you stay updated about your orders and special offers. You can change these settings anytime.':
        'تساعدك الإشعارات على متابعة طلباتك والعروض الخاصة. يمكنك تغيير هذه الإعدادات في أي وقت.',
    'Notification preferences saved!': 'تم حفظ تفضيلات الإشعارات!',
    'No orders yet': 'لا توجد طلبات بعد',
    'Your order history will appear here': 'سيظهر سجل طلباتك هنا',
    'Delete All Orders': 'حذف جميع الطلبات',
    'View Details': 'عرض التفاصيل',
    'Track': 'تتبع',
    'Reorder': 'إعادة الطلب',
    'Items:': 'الأصناف:',
    'Special Instructions: {instructions}': 'تعليمات خاصة: {instructions}',
    'Items added to cart!': 'تمت إضافة الأصناف إلى السلة!',
    'Are you sure you want to delete this order?':
        'هل أنت متأكد من حذف هذا الطلب؟',
    'Are you sure you want to delete all {count} order(s)?':
        'هل أنت متأكد من حذف جميع الطلبات وعددها {count}؟',
    'Warning:': 'تحذير:',
    'Delete All': 'حذف الكل',
    'User not authenticated': 'المستخدم غير مسجل الدخول',
    'All orders deleted successfully': 'تم حذف جميع الطلبات بنجاح',
    'Failed to delete all orders: {error}': 'تعذر حذف جميع الطلبات: {error}',
    '+ {count} more': '+ {count} أخرى',
    'Ordered on {date}': 'تاريخ الطلب: {date}',
    'Ordered: {date}': 'تم الطلب: {date}',
    'Subtotal: {amount}': 'المجموع الفرعي: {amount}',
    'Tax: {amount}': 'الضريبة: {amount}',
    '• This order will be removed from your order history\n'
            '• Analytics and business data will be preserved\n'
            '• This action cannot be undone':
        '• ستتم إزالة هذا الطلب من سجل طلباتك\n'
        '• ستظل بيانات التحليلات والأعمال محفوظة\n'
        '• لا يمكن التراجع عن هذا الإجراء',
    'Orders will appear here when customers place them':
        'ستظهر الطلبات هنا عندما يرسل العملاء طلباتهم',
    'Customer: {name}': 'العميل: {name}',
    'Phone: {phone}': 'الهاتف: {phone}',
    'Accept Order': 'قبول الطلب',
    'Cancel Order': 'إلغاء الطلب',
    'Start Preparing': 'بدء التحضير',
    'Mark Ready': 'تحديد الطلب كجاهز',
    'Order accepted': 'تم قبول الطلب',
    'Order preparation started': 'بدأ تحضير الطلب',
    'Order marked as ready': 'تم تحديد الطلب كجاهز',
    'Are you sure you want to cancel this order?':
        'هل أنت متأكد من إلغاء هذا الطلب؟',
    'Order cancelled': 'تم إلغاء الطلب',
    'Failed to delete order': 'تعذر حذف الطلب',
    'Order Details': 'تفاصيل الطلب',
    'Order not found': 'لم يتم العثور على الطلب',
    'Order placed {time}': 'تم الطلب {time}',
    'Customer Information': 'معلومات العميل',
    'Order Items': 'أصناف الطلب',
    'Restaurant': 'المطعم',
    'N/A': 'غير متاح',
    'Cash on delivery: collect {amount}':
        'الدفع نقدًا عند التوصيل: استلم {amount}',
    'Paid by card: nothing to collect':
        'تم الدفع بالبطاقة: لا يوجد مبلغ للتحصيل',
    'Pickup Order': 'استلام الطلب',
    'Mark Delivered': 'تحديد الطلب كمُسلّم',
    'Customer': 'العميل',
    'Navigation': 'التنقل',
    'Customer location not loaded yet': 'لم يتم تحميل موقع العميل بعد',
    'Order picked up! Navigating to customer...':
        'تم استلام الطلب! جارٍ التوجه إلى العميل...',
    'Mark as Picked Up': 'تحديد الطلب كمستلم',
    'Mark as Delivered': 'تحديد الطلب كمُسلّم',
    'My Location': 'موقعي',
    'Delivery Address': 'عنوان التوصيل',
    'Special Instructions': 'تعليمات خاصة',
    'Call Customer': 'اتصال بالعميل',
    'Assign Driver': 'تعيين سائق',
    'Cannot make phone call to {phone}': 'تعذر الاتصال برقم الهاتف {phone}',
    'Error calling customer: {error}': 'خطأ أثناء الاتصال بالعميل: {error}',
    'Location services are disabled. Please enable location services.':
        'خدمات الموقع معطلة. يرجى تفعيل خدمات الموقع.',
    'Location permissions are denied. Please grant location permissions.':
        'تم رفض إذن الوصول إلى الموقع. يرجى منح إذن الموقع.',
    'Location permissions are permanently denied. Please enable in app settings.':
        'تم رفض إذن الموقع نهائيًا. يرجى تفعيله من إعدادات التطبيق.',
    'Failed to load order details: {error}': 'تعذر تحميل تفاصيل الطلب: {error}',
    'Customer - Delivery': 'العميل - التوصيل',
    'Deliver order here': 'توصيل الطلب إلى هنا',
    'Switching to {destination}...': 'جارٍ التوجه إلى {destination}...',
    'Uploading...': 'جارٍ الرفع...',
    'Save Changes': 'حفظ التغييرات',
    'Save Vehicle Settings': 'حفظ إعدادات المركبة',
    'Please enter your name': 'يرجى إدخال اسمك',
    'Please enter your phone number': 'يرجى إدخال رقم هاتفك',
    'Please enter your vehicle type': 'يرجى إدخال نوع المركبة',
    'Please enter your vehicle model': 'يرجى إدخال طراز المركبة',
    'Please enter your vehicle color': 'يرجى إدخال لون المركبة',
    'Please enter your license number': 'يرجى إدخال رقم الرخصة',
    'Vehicle Model': 'طراز المركبة',
    'Vehicle Color': 'لون المركبة',
    'e.g., Car, Motorcycle, Bicycle': 'مثل سيارة أو دراجة نارية أو هوائية',
    'e.g., Toyota Corolla, Honda CBR': 'مثل تويوتا كورولا أو هوندا CBR',
    'e.g., Red, Blue, White': 'مثل الأحمر أو الأزرق أو الأبيض',
    'Your driving license number': 'رقم رخصة القيادة',
    'Vehicle Status': 'حالة المركبة',
    'Your vehicle is currently available for delivery orders. You can toggle this status from the main dashboard.':
        'مركبتك متاحة حاليًا لطلبات التوصيل. يمكنك تغيير هذه الحالة من لوحة التحكم الرئيسية.',
    'Open': 'مفتوح',
    'Closed': 'مغلق',
    'Please enter email': 'يرجى إدخال البريد الإلكتروني',
    'Please enter a valid email': 'يرجى إدخال بريد إلكتروني صالح',
    'Profile picture updated successfully!':
        'تم تحديث صورة الملف الشخصي بنجاح!',
    'Error picking image: {error}': 'تعذر اختيار الصورة: {error}',
    'Error uploading image: {error}': 'تعذر رفع الصورة: {error}',
    'Error updating profile: {error}': 'تعذر تحديث الملف الشخصي: {error}',
    'Failed to update profile: {error}': 'تعذر تحديث الملف الشخصي: {error}',
    'Vehicle settings updated successfully!': 'تم تحديث إعدادات المركبة بنجاح!',
    'Failed to update vehicle settings: {error}':
        'تعذر تحديث إعدادات المركبة: {error}',
    'Saved, but we could not find this address on the map. Add the street and city so drivers can find you.':
        'تم الحفظ، لكن تعذر العثور على هذا العنوان على الخريطة. أضف اسم الشارع والمدينة ليتمكن السائقون من الوصول إليك.',
    'Frequently Asked Questions': 'الأسئلة الشائعة',
    'How do I manage my orders?': 'كيف أدير طلباتي؟',
    'Go to the Orders tab to see all customer orders. Click on any order to view details and assign a driver.':
        'انتقل إلى تبويب الطلبات لمشاهدة طلبات العملاء. اضغط على أي طلب لعرض تفاصيله وتعيين سائق.',
    'How do I assign a driver to an order?': 'كيف أعيّن سائقًا لطلب؟',
    'Click on a pending order, then click "Find & Assign Driver" to select an available driver.':
        'اضغط على طلب قيد الانتظار، ثم اختر "البحث عن سائق وتعيينه" لتحديد سائق متاح.',
    'How do I mark an order as picked up?': 'كيف أضع علامة على استلام الطلب؟',
    'When a driver arrives to collect the order, click "Mark as Picked Up" in the order details.':
        'عند وصول السائق لاستلام الطلب، اضغط على "تحديد كمستلم" في تفاصيل الطلب.',
    'How do I update my restaurant information?': 'كيف أُحدّث معلومات مطعمي؟',
    'Go to Profile > Edit Profile to update your restaurant details.':
        'انتقل إلى الملف الشخصي ثم تعديل الملف الشخصي لتحديث بيانات مطعمك.',
    'Find Driver': 'البحث عن سائق',
    'Finding available driver...': 'جارٍ البحث عن سائق متاح...',
    'Unknown': 'غير معروف',
    '{count} item(s)': '{count} عنصر',
    '• {name} x{quantity} - {price}': '• {name} ×{quantity} - {price}',
    'Available for delivery': 'متاح للتوصيل',
    'ASSIGN': 'تعيين',
    'Failed to assign driver: {error}': 'تعذر تعيين السائق: {error}',
    'Error loading drivers': 'تعذر تحميل السائقين',
    'There are no available drivers at the moment.':
        'لا يوجد سائقون متاحون في الوقت الحالي.',
    'Refresh': 'تحديث',
    'CLOSEST': 'الأقرب',
    'Vehicle: {vehicle}': 'المركبة: {vehicle}',
    'D': 'س',
    'Version': 'الإصدار',
    'Platform': 'المنصة',
    'Android & iOS': 'أندرويد وiOS',
    'Send us an email at hello@enginex.ink and we\'ll get back to you within 24 hours.':
        'راسلنا عبر البريد الإلكتروني hello@enginex.ink وسنرد عليك خلال 24 ساعة.',
    'Call us at +36204267723 for immediate assistance. Available Monday-Friday, 9 AM - 6 PM.':
        'اتصل بنا على الرقم +36204267723 للحصول على مساعدة فورية. متاح من الاثنين إلى الجمعة، من 9 صباحًا حتى 6 مساءً.',
    'How do I place an order?': 'كيف أقدم طلبًا؟',
    'Browse restaurants, select items, add to cart, and checkout with your payment method.':
        'تصفح المطاعم، واختر الأصناف، وأضفها إلى السلة، ثم أكمل الطلب باستخدام طريقة الدفع.',
    'How long does delivery take?': 'كم يستغرق التوصيل؟',
    'Delivery times vary by restaurant, typically 30-60 minutes.':
        'تختلف مدة التوصيل حسب المطعم، وعادةً ما تتراوح بين 30 و60 دقيقة.',
    'Can I track my order?': 'هل يمكنني تتبع طلبي؟',
    'Yes! You can track your order in real-time from the order details screen.':
        'نعم! يمكنك تتبع طلبك مباشرةً من شاشة تفاصيل الطلب.',
    'What payment methods do you accept?': 'ما طرق الدفع المقبولة؟',
    'We accept all major credit cards, debit cards, and digital wallets.':
        'نقبل بطاقات الائتمان والخصم الرئيسية والمحافظ الرقمية.',
    'Can I cancel my order?': 'هل يمكنني إلغاء طلبي؟',
    'You can cancel your order before it\'s confirmed by the restaurant.':
        'يمكنك إلغاء طلبك قبل أن يؤكده المطعم.',
    'Contact Support': 'التواصل مع الدعم',
    'Call Us': 'اتصل بنا',
    'Email Us': 'راسلنا',
    'Report Issues': 'الإبلاغ عن مشكلة',
    'Report a Bug': 'الإبلاغ عن خلل',
    'Found something that\'s not working?': 'هل وجدت شيئًا لا يعمل؟',
    'Send Feedback': 'إرسال ملاحظات',
    'Help us improve our app': 'ساعدنا على تحسين التطبيق',
    'Restaurant Issues': 'مشكلات المطعم',
    'Problems with a specific restaurant?': 'هل تواجه مشكلة مع مطعم محدد؟',
    'App Information': 'معلومات التطبيق',
    'Last Updated': 'آخر تحديث',
    'January 2025': 'يناير 2025',
    'View our terms and conditions': 'اطلع على الشروط والأحكام',
    'How we handle your data': 'كيفية تعاملنا مع بياناتك',
    'Could not make phone call': 'تعذر إجراء المكالمة الهاتفية',
    'Could not open email client': 'تعذر فتح تطبيق البريد الإلكتروني',
    'Bug Report': 'الإبلاغ عن خلل',
    'Describe the bug you encountered:': 'صف الخلل الذي واجهته:',
    'Feedback': 'ملاحظات',
    'Share your feedback with us:': 'شاركنا ملاحظاتك:',
    'Select Restaurant': 'اختر مطعمًا',
    'Report Issue - {name}': 'الإبلاغ عن مشكلة - {name}',
    'This issue will be sent to: {email}':
        'سيتم إرسال هذه المشكلة إلى: {email}',
    'Describe the issue with this restaurant:':
        'صف المشكلة المتعلقة بهذا المطعم:',
    'Send to Restaurant': 'إرسال إلى المطعم',
    'Issue report sent to {name}': 'تم إرسال البلاغ إلى {name}',
    'This will be sent to: {email}': 'سيتم إرسال هذا إلى: {email}',
    'Send Email': 'إرسال بريد إلكتروني',
    '{type} sent successfully!': 'تم إرسال {type} بنجاح!',
    'Describe your issue or feedback...': 'صف المشكلة أو اكتب ملاحظاتك...',
    'Send': 'إرسال',
    'About {name}': 'حول {name}',
    'snako is your one-stop solution for ordering food from your favorite restaurants. We connect you with the best local restaurants and deliver delicious meals right to your doorstep.':
        'سنَكو هو وجهتك لطلب الطعام من مطاعمك المفضلة. نوصلك بأفضل المطاعم المحلية ونوصل الوجبات الشهية إلى باب منزلك.',
    'Features:': 'الميزات:',
    '• Browse restaurants and menus': '• تصفح المطاعم والقوائم',
    '• Real-time order tracking': '• تتبع الطلبات مباشرةً',
    '• Secure payment processing': '• معالجة دفع آمنة',
    '• Fast and reliable delivery': '• توصيل سريع وموثوق',
    '• Customer reviews and ratings': '• تقييمات وآراء العملاء',
    'Development Information': 'معلومات التطوير',
    'Built with': 'مبني باستخدام',
    'Backend': 'الخلفية البرمجية',
    'Database': 'قاعدة البيانات',
    'Authentication': 'المصادقة',
    'Storage': 'التخزين',
    'Developer': 'المطور',
    'Year': 'السنة',
    'Legal Information': 'المعلومات القانونية',
    'Terms of Service': 'شروط الخدمة',
    'Privacy Policy': 'سياسة الخصوصية',
    'Copyright': 'حقوق النشر',
    'Made with love for food lovers': 'صُنع بحب لعشاق الطعام',
    'Our terms of service outline the rules and regulations for using our app. By using our service, you agree to these terms.':
        'توضح شروط الخدمة القواعد والضوابط لاستخدام التطبيق. باستخدامك للخدمة، فإنك توافق على هذه الشروط.',
    'We are committed to protecting your privacy. This policy explains how we collect, use, and safeguard your personal information.':
        'نلتزم بحماية خصوصيتك. توضح هذه السياسة كيفية جمع معلوماتك الشخصية واستخدامها وحمايتها.',
    '© 2025 snako. All rights reserved. This app is developed as part of a thesis project.':
        '© 2025 سنَكو. جميع الحقوق محفوظة. طُوّر هذا التطبيق ضمن مشروع بحثي.',
    'How do I accept an order?': 'كيف أقبل طلبًا؟',
    'Go to the Available Orders tab, review the order details, and tap "Accept" to take the delivery.':
        'انتقل إلى تبويب الطلبات المتاحة، وراجع التفاصيل، ثم اضغط على «قبول» لاستلام مهمة التوصيل.',
    'How do I update my location?': 'كيف أحدث موقعي؟',
    'Your location is automatically updated when you have the app open. Make sure location permissions are enabled.':
        'يتم تحديث موقعك تلقائيًا عند فتح التطبيق. تأكد من تفعيل إذن الوصول إلى الموقع.',
    'How do I get paid?': 'كيف أتلقى مستحقاتي؟',
    'You earn 500 DZD per completed delivery. Earnings are calculated daily and shown in the Earnings section.':
        'تحصل على 500 دج مقابل كل عملية توصيل مكتملة. تُحسب الأرباح يوميًا وتظهر في قسم الأرباح.',
    'What if I can\'t find the delivery address?':
        'ماذا أفعل إذا لم أجد عنوان التوصيل؟',
    'Use the navigation feature in the order details, or contact the customer using the provided phone number.':
        'استخدم ميزة التنقل في تفاصيل الطلب، أو اتصل بالعميل على رقم الهاتف المرفق.',
    'How do I report a problem?': 'كيف أبلغ عن مشكلة؟',
    'Contact support using the phone number or email above, or use the report issue feature in the app.':
        'تواصل مع الدعم عبر رقم الهاتف أو البريد أعلاه، أو استخدم ميزة الإبلاغ عن مشكلة في التطبيق.',
    'Contact Information': 'معلومات الاتصال',
    'Call Support': 'الاتصال بالدعم',
    'Report an Issue': 'الإبلاغ عن مشكلة',
    'Report technical issues or app problems':
        'الإبلاغ عن مشكلات تقنية أو أعطال في التطبيق',
    'Share your suggestions and feedback': 'شارك اقتراحاتك وملاحظاتك',
    'General Support': 'الدعم العام',
    'Get help with account or delivery issues':
        'الحصول على مساعدة بشأن الحساب أو التوصيل',
    'This will be sent to: hello@enginex.ink':
        'سيتم إرسال هذا إلى: hello@enginex.ink',
    'Add Payment Method': 'إضافة طريقة دفع',
    'Card Type': 'نوع البطاقة',
    'Please enter a valid card number': 'يرجى إدخال رقم بطاقة صالح',
    'Card Holder Name': 'اسم حامل البطاقة',
    'Please enter card holder name': 'يرجى إدخال اسم حامل البطاقة',
    'MM/YY format': 'صيغة شهر/سنة',
    'Set as default payment method': 'تعيين كطريقة الدفع الافتراضية',
    'This will be used for future orders': 'سيتم استخدامها للطلبات المستقبلية',
    'Your Payment Methods': 'طرق الدفع الخاصة بك',
    'No payment methods yet': 'لا توجد طرق دفع حتى الآن',
    'Add your first payment method above': 'أضف طريقة الدفع الأولى أعلاه',
    'Delete Payment Method': 'حذف طريقة الدفع',
    'Remove Payment Method': 'إزالة طريقة الدفع',
    'Are you sure you want to remove {brand} •••• {last4}?':
        'هل أنت متأكد من إزالة {brand} •••• {last4}؟',
    'Failed to load payment methods: {error}': 'تعذر تحميل طرق الدفع: {error}',
    'No Payment Methods': 'لا توجد طرق دفع',
    'Add a payment method to make orders': 'أضف طريقة دفع لإجراء الطلبات',
    'No payment methods': 'لا توجد طرق دفع',
    'Add a payment method to get started': 'أضف طريقة دفع للبدء',
    'Credit Card': 'بطاقة ائتمان',
    'Payment method set as default': 'تم تعيين طريقة الدفع كافتراضية',
    'Edit functionality coming soon!': 'ستتوفر ميزة التعديل قريبًا!',
    'Are you sure you want to delete this payment method?':
        'هل أنت متأكد من حذف طريقة الدفع هذه؟',
    'Select Payment Method': 'اختر طريقة الدفع',
    'Saved Payment Method': 'طريقة الدفع المحفوظة',
    'New Card': 'بطاقة جديدة',
    'Pay': 'ادفع',
    'CVV must be 3 digits': 'يجب أن يتكون رمز CVV من 3 أرقام',
    'Save this payment method for future orders':
        'حفظ طريقة الدفع هذه للطلبات المستقبلية',
    'Place order · {amount}': 'تأكيد الطلب · {amount}',
    'Your payment information is secure and encrypted with Stripe.':
        'معلومات الدفع آمنة ومشفرة باستخدام Stripe.',
    'Please select a payment method': 'يرجى اختيار طريقة دفع',
    'Enter CVV': 'أدخل رمز CVV',
    'Enter CVV for card ending in {last4}':
        'أدخل رمز CVV للبطاقة المنتهية بـ {last4}',
    'Are you sure you want to delete this payment method?\n\n**** **** **** {last4}':
        'هل أنت متأكد من حذف طريقة الدفع هذه؟\n\n**** **** **** {last4}',
    'Expires {date}': 'تنتهي في {date}',
    'DEFAULT': 'افتراضية',
    'Set as Default': 'تعيين كافتراضية',
    'Payment method added successfully!': 'تمت إضافة طريقة الدفع بنجاح!',
    'Default payment method updated': 'تم تحديث طريقة الدفع الافتراضية',
    'Payment method removed': 'تمت إزالة طريقة الدفع',
    'Payment method deleted': 'تم حذف طريقة الدفع',
    '• All orders will be removed from your order history\n'
            '• Analytics and business data will be preserved\n'
            '• This action cannot be undone':
        '• ستتم إزالة جميع الطلبات من سجل طلباتك\n'
        '• ستظل بيانات التحليلات والأعمال محفوظة\n'
        '• لا يمكن التراجع عن هذا الإجراء',
    // Send an order to all nearby drivers; orders list and order details.
    'Send to all nearby drivers': 'إرسال لكل السائقين القريبين',
    'Send to all nearby drivers?': 'إرسال الطلب لكل السائقين القريبين؟',
    'Every available driver near your store gets this order. The first one to accept takes it.':
        'يصل الطلب لكل سائق متاح قريب من محلك، وأول من يقبله يأخذه.',
    'Sent to {count} nearby drivers. The first to accept takes it.':
        'أُرسل الطلب إلى {count} سائق قريب. أول من يقبل يأخذه.',
    'No driver is near your store right now. The order stays open, so any driver can still take it.':
        'لا يوجد سائق قريب من محلك الآن. يبقى الطلب مفتوحا ويمكن لأي سائق أخذه.',
    'Could not send the order: {error}': 'تعذر إرسال الطلب: {error}',
    'No favourite driver? Send it to everyone nearby: the first to accept takes it.':
        'ما عندكش سائق مفضل؟ أرسل الطلب لكل السائقين القريبين، وأول من يقبل يأخذه.',
    'Sent to nearby drivers: the first to accept takes it.':
        'أُرسل للسائقين القريبين: أول من يقبل يأخذ الطلب.',
    'Send again': 'إرسال مرة أخرى',
    'New order near you': 'طلب جديد قريب منك',
    'Open to nearby drivers': 'مفتوح للسائقين القريبين',
    'Phone number copied: {phone}': 'تم نسخ رقم الهاتف: {phone}',
    'Orders are taking too long to load. Check your internet connection and try again.':
        'الطلبات تأخذ وقتا طويلا للتحميل. تحقق من اتصال الإنترنت ثم أعد المحاولة.',
    'Set your store location first (Profile > Store location).':
        'حدد موقع محلك أولا (الملف الشخصي > موقع المحل).',
    'A driver already has this order.': 'هذا الطلب عند سائق بالفعل.',
    'This order can no longer be delivered.':
        'لم يعد بالإمكان توصيل هذا الطلب.',
    'This order belongs to another store.': 'هذا الطلب تابع لمحل آخر.',
    'Choose an order.': 'اختر طلبا.',
    'This order no longer exists.': 'هذا الطلب لم يعد موجودا.',
    'Sign in first.': 'سجّل الدخول أولا.',
    'Choose a driver': 'اختر سائقا',
    'My orders':
        'طلباتي',
    'Sign in to follow your orders':
        'سجّل الدخول لمتابعة طلباتك',
    'Your orders and their delivery appear here.':
        'تظهر هنا طلباتك وتوصيلها.',
    'Could not load your orders. Pull to try again.':
        'تعذر تحميل طلباتك. أعد المحاولة.',
    'No order on the way right now.':
        'لا يوجد طلب في الطريق الآن.',
    'Past orders':
        'الطلبات السابقة',
    'Waiting for the store':
        'في انتظار المحل',
    'Accepted by the store':
        'قبله المحل',
    'Being prepared':
        'قيد التحضير',
    'Ready, waiting for the driver':
        'جاهز، في انتظار السائق',
    'On the way to you':
        'في الطريق إليك',
    'You':
        'أنت',
    'Your order':
        'طلبك',
    'The map shows your driver as soon as one takes the order.':
        'تُظهر الخريطة سائقك فور استلامه للطلب.',
    'Waiting for the driver location...':
        'في انتظار موقع السائق...',
    'Your driver':
        'سائقك',
    'Call the driver':
        'اتصل بالسائق',
    'Full map':
        'الخريطة كاملة',
    'Driver: {min} min away · {distance}':
        'السائق: على بعد {min} د · {distance}',
    'Driver to the store: {min} min · {distance}':
        'السائق نحو المحل: {min} د · {distance}',
    'Motorcycle':
        'دراجة نارية',
    'Scooter':
        'سكوتر',
    'Car':
        'سيارة',
    'Bicycle':
        'دراجة هوائية',
    'Electric scooter':
        'تروتينات كهربائية',
    'Van':
        'شاحنة صغيرة (فورقون)',
    'Truck':
        'شاحنة',
    'Tricycle':
        'دراجة ثلاثية',
    'On foot':
        'مشيا على الأقدام',
    'Choose your vehicle':
        'اختر مركبتك',
    'Please choose your vehicle':
        'يرجى اختيار مركبتك',
    'Drinks you have':
        'المشروبات المتوفرة عندك',
    'Tick the drinks you sell. Customers tick the ones they want.':
        'أشّر على المشروبات التي تبيعها. يختار الزبون منها ما يريد.',
    'Another drink':
        'مشروب آخر',
    '{count} drinks ticked':
        'تم اختيار {count} مشروبات',
    'Choose your drinks':
        'اختر مشروباتك',
    'Tick one or more. The quantity is for each drink.':
        'اختر واحدا أو أكثر. الكمية لكل مشروب.',
    'Coffee':
        'قهوة',
    'Tea':
        'شاي',
    'Lben':
        'لبن',
    'Raïb':
        'رايب',
    'Owner mode':
        'وضع المالك',
    'Change PIN':
        'تغيير الرمز',
    'Lock':
        'قفل',
    'Purchases':
        'المشتريات',
    'Workers':
        'العمال',
    'Reports':
        'التقارير',
    'Zakat':
        'الزكاة',
    '4 to 6 digits':
        'من 4 إلى 6 أرقام',
    'Current PIN':
        'الرمز الحالي',
    'New PIN':
        'الرمز الجديد',
    'Repeat the new PIN':
        'أعد كتابة الرمز الجديد',
    'The two PINs are different.':
        'الرمزان غير متطابقين.',
    'Owner PIN saved.':
        'تم حفظ رمز المالك.',
    'The PIN must be 4 to 6 digits.':
        'يجب أن يتكون الرمز من 4 إلى 6 أرقام.',
    'Forgot your owner PIN?':
        'نسيت رمز المالك؟',
    'For safety, sign out and sign in again with your account password, then come back here within 5 minutes to set a new PIN.':
        'للأمان، سجّل الخروج ثم ادخل من جديد بكلمة سر حسابك، وارجع هنا خلال 5 دقائق لتضع رمزا جديدا.',
    'Enter your owner PIN':
        'أدخل رمز المالك',
    'Create your owner PIN. Only you should know it: the cashier cannot open owner mode.':
        'أنشئ رمز المالك. يجب أن تعرفه أنت فقط: الكاشير لا يستطيع فتح وضع المالك.',
    'PIN':
        'الرمز',
    'Save PIN and open':
        'احفظ الرمز وافتح',
    'Forgot PIN?':
        'نسيت الرمز؟',
    'Wrong PIN.':
        'رمز خاطئ.',
    'Wrong current PIN.':
        'الرمز الحالي خاطئ.',
    'Set your owner PIN first.':
        'ضع رمز المالك أولا.',
    'Owner mode is not switched on for this store.':
        'وضع المالك غير مفعّل لهذا المحل.',
    'Owner mode is only for the store owner.':
        'وضع المالك لصاحب المحل فقط.',
    'Previous day':
        'اليوم السابق',
    'Next day':
        'اليوم التالي',
    'Total price (DA)':
        'السعر الإجمالي (دج)',
    'Saved':
        'تم الحفظ',
    'Catering':
        'طلبيات خارجية',
    'Rent':
        'الكراء',
    'Electricity':
        'الكهرباء',
    'Water':
        'الماء',
    'Repairs':
        'تصليحات',
    'Transport':
        'النقل',
    'Net profit of the day':
        'صافي ربح اليوم',
    'Cash left in the drawer':
        'المتبقي في الصندوق',
    'Cash in':
        'المداخيل',
    'Counter sales':
        'مبيعات الكاونتر',
    'Snako orders':
        'طلبات سناكو',
    'Other income':
        'مداخيل أخرى',
    'Total in':
        'مجموع المداخيل',
    'Add income':
        'إضافة مدخول',
    'Cash out':
        'المصاريف',
    'Expenses':
        'مصاريف أخرى',
    'Workers\' pay':
        'أجرة العمال',
    'Total out':
        'مجموع المصاريف',
    'Advances to workers':
        'تسبيقات العمال',
    'Add expense':
        'إضافة مصروف',
    'Workers today':
        'العمال اليوم',
    'Add your workers in the Workers tab.':
        'أضف عمالك في تبويب العمال.',
    'Present':
        'حاضر',
    'Half day':
        'نصف يوم',
    'Absent':
        'غائب',
    'Advance':
        'تسبيق',
    'Give an advance':
        'إعطاء تسبيق',
    'Amount (DA), 0 to remove':
        'المبلغ (دج)، 0 للحذف',
    'What did you buy? Tap an item.':
        'ماذا اشتريت؟ اضغط على صنف.',
    'This day\'s purchases':
        'مشتريات هذا اليوم',
    'Nothing bought yet.':
        'لم تُسجل مشتريات بعد.',
    'Meat':
        'اللحم',
    'Chicken':
        'الدجاج',
    'Bread':
        'الخبز',
    'Oil':
        'الزيت',
    'Gas':
        'الغاز',
    'Cheese':
        'الجبن',
    'Vegetables':
        'الخضر',
    'Potatoes':
        'البطاطا',
    'Drinks':
        'المشروبات',
    'Sauces':
        'الصلصات',
    'Packaging':
        'التغليف',
    'kg':
        'كغ',
    'piece':
        'قطعة',
    'L':
        'لتر',
    'bottle':
        'قارورة',
    'Add a worker':
        'إضافة عامل',
    'Edit worker':
        'تعديل العامل',
    'Daily pay (DA)':
        'الأجرة اليومية (دج)',
    'Daily pay':
        'الأجرة اليومية',
    'Past days keep their pay in the reports. From today this worker is not paid.':
        'تبقى أجور الأيام السابقة في التقارير. ابتداء من اليوم لا يتقاضى هذا العامل أجرا.',
    'Add your workers with their daily pay. Each day, mark who came in the Today tab.':
        'أضف عمالك مع أجرتهم اليومية. كل يوم، حدد من حضر في تبويب اليوم.',
    'Former workers':
        'عمال سابقون',
    'Left on':
        'غادر في',
    'Month':
        'الشهر',
    'Net profit':
        'صافي الربح',
    'Best day':
        'أفضل يوم',
    'Weakest day':
        'أضعف يوم',
    'Days with activity':
        'أيام العمل',
    'Where the money went':
        'أين ذهبت الأموال',
    'By month':
        'حسب الشهر',
    'By day':
        'حسب اليوم',
    'In':
        'دخل',
    'Out':
        'خرج',
    'Your zakat day (Hijri)':
        'يوم زكاتك (هجري)',
    'Zakat year':
        'سنة الزكاة',
    'Net profit in this zakat year so far':
        'صافي الربح في سنة الزكاة هذه حتى الآن',
    'On your zakat day, enter what the store owns:':
        'في يوم زكاتك، أدخل ما يملكه المحل:',
    'Cash (drawer, bank, CCP)':
        'السيولة (الصندوق، البنك، CCP)',
    'Value of the stock (at cost)':
        'قيمة السلع المخزنة (بسعر الشراء)',
    'Money owed to you':
        'الديون التي لك',
    'Your debts to pay':
        'الديون التي عليك',
    'Gold price per gram today':
        'سعر غرام الذهب اليوم',
    'Zakat base':
        'وعاء الزكاة',
    'Nisab (85 g of gold)':
        'النصاب (85 غ من الذهب)',
    'Enter the gold price to know the nisab.':
        'أدخل سعر الذهب لمعرفة النصاب.',
    'Zakat to pay (2.5%)':
        'الزكاة الواجبة (2.5%)',
    'Below the nisab: no zakat due.':
        'أقل من النصاب: لا زكاة واجبة.',
    'Save this year':
        'حفظ هذه السنة',
    'This is an estimate to help you. For your own case, ask a scholar.':
        'هذا تقدير لمساعدتك. لحالتك الخاصة، اسأل أهل العلم.',
    'Purchases & stock':
        'المشتريات والمخزون',
    'wrong PIN tries since you last opened owner mode. If it was not you, change your PIN.':
        'محاولات برمز خاطئ منذ آخر مرة فتحت فيها وضع المالك. إن لم تكن أنت، غيّر الرمز.',
    'Owner mode was locked. Enter your PIN again.':
        'تم قفل وضع المالك. أدخل الرمز مرة أخرى.',
    'Amount (DA)':
        'المبلغ (دج)',
    'Contact the Snako team: after checking it is you, they remove the old PIN. Your books are kept, and you create a new PIN here.':
        'تواصل مع فريق سناكو: بعد التأكد من هويتك يحذفون الرمز القديم. تبقى حساباتك كما هي، وتنشئ رمزاً جديداً هنا.',
    'Not paid yet (credit)':
        'لم يُدفع بعد (كريدي)',
    'The supplier is paid later; the money stays in the drawer until then.':
        'يُدفع للمورد لاحقاً؛ يبقى المال في الدرج حتى ذلك الحين.',
    'Supplier':
        'المورد',
    'Supplier payment':
        'دفع للمورد',
    'Enter the price.':
        'أدخل السعر.',
    'Write the supplier name.':
        'اكتب اسم المورد.',
    'This record will be removed from the books.':
        'سيُحذف هذا السجل من الحسابات.',
    'Credit':
        'كريدي',
    'Day report':
        'تقرير اليوم',
    'Cash expected in the drawer':
        'المال المتوقع في الدرج',
    'Counted':
        'المعدود',
    'Copy the day report':
        'نسخ تقرير اليوم',
    'Report copied: paste it in WhatsApp or SMS.':
        'تم نسخ التقرير: الصقه في واتساب أو رسالة.',
    'Costs':
        'التكاليف',
    'The drawer':
        'الدرج (الكاسة)',
    'Paid in cash':
        'مدفوع نقداً',
    'Bought on credit (not paid yet)':
        'مشتريات بالكريدي (لم تُدفع بعد)',
    'Pay of workers paid later':
        'أجرة عمال تُدفع لاحقاً',
    'Pay handed to workers':
        'أجرة سُلّمت للعمال',
    'Paid to suppliers':
        'مدفوع للموردين',
    'Missing':
        'ناقص',
    'Extra':
        'زائد',
    'Matches':
        'مطابق',
    'Count the drawer':
        'عدّ الدرج',
    'Count again':
        'عدّ من جديد',
    'Cash counted in the drawer':
        'المال المعدود في الدرج',
    'Count the money in the drawer at closing. Leave empty to remove the count.':
        'عدّ المال في الدرج عند الإغلاق. اتركه فارغاً لحذف العدّ.',
    'Count':
        'عدّ',
    'How much is left now?':
        'كم بقي الآن؟',
    'Stock':
        'المخزون',
    'Last count plus what you bought since. Tap an item to count what is left.':
        'آخر عدّ زائد ما اشتريته بعده. اضغط على مادة لعدّ ما بقي.',
    'Stock appears here when you record purchases with a quantity.':
        'يظهر المخزون هنا عندما تسجل مشتريات مع الكمية.',
    'Not counted yet':
        'لم يُعدّ بعد',
    'Counted on':
        'عُدّ في',
    'Debts to suppliers':
        'ديون الموردين',
    'No debts. When you buy on credit, the supplier appears here.':
        'لا ديون. عندما تشتري بالكريدي يظهر المورد هنا.',
    'You paid more than you owe':
        'دفعت أكثر مما عليك',
    'Still to pay':
        'الباقي للدفع',
    'Paid every day in cash':
        'يُدفع له كل يوم نقداً',
    'The pay leaves the drawer each day.':
        'تخرج الأجرة من الدرج كل يوم.',
    'The pay adds up; you pay it later (week or month).':
        'تتجمع الأجرة وتدفعها لاحقاً (أسبوع أو شهر).',
    'Write the name and the daily pay.':
        'اكتب الاسم والأجرة اليومية.',
    'Paid on this day (total)':
        'المدفوع في هذا اليوم (المجموع)',
    'Owed to the worker':
        'المستحق للعامل',
    'paid every day':
        'يُدفع يومياً',
    'paid later':
        'يُدفع لاحقاً',
    'This month':
        'هذا الشهر',
    'Days worked':
        'أيام العمل',
    'Earned':
        'المستحق',
    'Advances':
        'التسبيقات',
    'Pay handed over':
        'الأجرة المسلّمة',
    'The worker owes you':
        'العامل مدين لك',
    'Summary':
        'الملخص',
    'Highlights':
        'أبرز الأرقام',
    'Nothing recorded in this period.':
        'لا شيء مسجل في هذه الفترة.',
    'No income or expense yet. Purchases are in the Purchases tab.':
        'لا مداخيل ولا مصاريف بعد. المشتريات في تبويب المشتريات.',
    'From your books':
        'من حساباتك',
    'Too many wrong PINs. Try again later.':
        'محاولات خاطئة كثيرة. حاول لاحقاً.',
    'Choose a partner.':
        'اختر شريكاً.',
    'This partner has not set up the store yet.':
        'هذا الشريك لم يجهز متجره بعد.',
    'By distance, from 150 DA':
        'حسب المسافة، من 150 دج',
    'Total (food):':
        'المجموع (الأكل):',
    'About {minutes} min · {km} km by road':
        'حوالي {minutes} دقيقة · {km} كم عبر الطريق',
    'One driver picks up from all the stores.':
        'سائق واحد يستلم من كل المحلات.',
    'Delivery fee':
        'سعر التوصيل',
    'Set automatically by Snako from the road distance.':
        'يحدده سناكو تلقائياً حسب مسافة الطريق.',
    'Delivery fee and time are automatic':
        'سعر ووقت التوصيل تلقائيان',
    'Snako calculates them from the road distance, and learns your preparation time from your orders.':
        'سناكو يحسبهما حسب مسافة الطريق، ويتعلم وقت تحضيرك من طلباتك.',
    'Preparation time':
        'وقت التحضير',
    'Order accepted. It is part of a multi-store delivery: the driver of the first store picks it up here.':
        'تم قبول الطلب. هو جزء من توصيل متعدد المحلات: سائق المحل الأول يستلمه من هنا.',
    'Multi-store delivery: one driver, chosen by the first store, picks up here too.':
        'توصيل متعدد المحلات: سائق واحد يختاره المحل الأول، ويستلم من هنا أيضاً.',
    'km by road':
        'كم عبر الطريق',
    'Preparation':
        'التحضير',
    'Delivery in':
        'التوصيل خلال',
    'Delivery set automatically by Snako':
        'التوصيل يحدده سناكو تلقائياً',
    'Multi-store delivery ({count} stores): your order carries the delivery fee and you choose the driver.':
        'توصيل متعدد المحلات ({count} محلات): طلبك يحمل سعر التوصيل وأنت تختار السائق.',
    'Multi-store delivery: the delivery fee is on the first store\'s order.':
        'توصيل متعدد المحلات: سعر التوصيل على طلب المحل الأول.',
    'You earn':
        'تربح',
    'Multi-store pickup: {count} stores, one trip to the customer.':
        'استلام من عدة محلات: {count} محلات، رحلة واحدة للزبون.',
    'You earn the whole delivery fee of each order. Snako sets it from the road distance (150 to 300 DZD for one store, more for multi-store orders). Your earnings are in the Earnings section.':
        'تربح كامل سعر التوصيل لكل طلب. سناكو يحدده حسب مسافة الطريق (من 150 إلى 300 دج لمحل واحد، وأكثر للطلبات من عدة محلات). أرباحك في قسم الأرباح.',
    'Arrives in about {minutes} min':
        'يصل خلال حوالي {minutes} دقيقة',
    'one driver for all your stores':
        'سائق واحد لكل محلاتك',
    'Choose your delivery address on the map.':
        'اختر عنوان التوصيل على الخريطة.',
    'A store in your cart has no location.':
        'أحد المحلات في سلتك ليس له موقع.',
    'The delivery fee is set automatically and cannot be changed.':
        'سعر التوصيل يُحدد تلقائياً ولا يمكن تغييره.',
    'This order is part of a multi-store delivery: the driver of the first store picks it up.':
        'هذا الطلب جزء من توصيل متعدد المحلات: سائق المحل الأول يستلمه.',
    'from':
        'من',
    'Customer reviews':
        'آراء الزبائن',
    'No reviews yet.':
        'لا توجد آراء بعد.',
    'A store':
        'محل',
    'A driver':
        'سائق',
    'A customer':
        'زبون',
    'Report':
        'إبلاغ',
    'Why is this review abusive?':
        'لماذا هذا الرأي مسيء؟',
    'Store answer':
        'رد المحل',
    'Answer':
        'رد',
    'Your answer':
        'ردك',
    'Sent':
        'تم الإرسال',
    'Rated':
        'تم التقييم',
    'Rate this order':
        'قيّم هذا الطلب',
    'How was it?':
        'كيف كانت التجربة؟',
    'The store':
        'المحل',
    'The driver':
        'السائق',
    'The customer':
        'الزبون',
    'Comment (optional)':
        'تعليق (اختياري)',
    'Send rating':
        'أرسل التقييم',
    'Thank you for your rating!':
        'شكراً على تقييمك!',
    'Order details':
        'تفاصيل الطلب',
    'Receipt':
        'الفاتورة',
    'Ratings':
        'التقييمات',
    'Order placed':
        'تم إرسال الطلب',
    'Discount':
        'تخفيض',
    'Order completed':
        'اكتمل الطلب',
    'Picked up by the driver':
        'استلمه السائق',
    'Delivered in {minutes} min':
        'وصل في {minutes} دقيقة',
    'You rated {who}':
        'قيّمت {who}',
    'the store':
        'المحل',
    'the driver':
        'السائق',
    'the customer':
        'الزبون',
    'The customer rated your store':
        'قيّم الزبون محلك',
    'Finished orders':
        'الطلبات المنتهية',
    'My rating':
        'تقييمي',
    'Sort by rating':
        'ترتيب حسب التقييم',
    'Food hot':
        'الأكل ساخن',
    'Tasty':
        'لذيذ',
    'Good portion':
        'كمية جيدة',
    'Well packed':
        'تغليف جيد',
    'Ready fast':
        'جاهز بسرعة',
    'Polite':
        'محترم',
    'Food cold':
        'الأكل بارد',
    'Wrong order':
        'طلب خاطئ',
    'Missing item':
        'ناقص شيء',
    'Slow':
        'بطيء',
    'Rude':
        'غير محترم',
    'Fast':
        'سريع',
    'On time':
        'في الوقت',
    'Careful with the food':
        'يحافظ على الأكل',
    'Late':
        'متأخر',
    'Food damaged':
        'الأكل متضرر',
    'Hard to reach':
        'صعب التواصل',
    'Ready on time':
        'جاهز في الوقت',
    'Easy to find':
        'سهل الإيجاد',
    'Customer not there':
        'الزبون غير موجود',
    'Wrong address':
        'عنوان خاطئ',
    'Refused the order':
        'رفض الطلب',
    'Choose 1 to 5 stars.':
        'اختر من 1 إلى 5 نجوم.',
    'You can rate once the order is delivered.':
        'يمكنك التقييم بعد توصيل الطلب.',
    'Ratings are open for 48 hours after delivery.':
        'التقييم متاح لمدة 48 ساعة بعد التوصيل.',
    'You already changed this rating once.':
        'لقد غيّرت هذا التقييم مرة من قبل.',
    'You were not part of this order.':
        'لست طرفاً في هذا الطلب.',
    'You already answered this review.':
        'لقد رددت على هذا الرأي من قبل.',
    'Delivered: rate the driver and the customer':
        'تم التوصيل: قيّم السائق والزبون',
  };

  static String translate(BuildContext context, String english) {
    if (Localizations.localeOf(context).languageCode != 'ar') {
      return english;
    }
    return _arabic[english] ?? english;
  }

  static String? translateValidation(BuildContext context, String? english) {
    return english == null ? null : translate(context, english);
  }

  static String format(
    BuildContext context,
    String english, {
    required Map<String, String> values,
  }) {
    var localized = translate(context, english);
    for (final entry in values.entries) {
      localized = localized.replaceAll('{${entry.key}}', entry.value);
    }
    return localized;
  }

  /// "5 min ago" in the app's language, for "Order placed {time}".
  static String relativeTime(BuildContext context, DateTime time) {
    final ago = DateTime.now().difference(time);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    if (ago.inDays > 7) {
      return '${time.day.toString().padLeft(2, '0')}/'
          '${time.month.toString().padLeft(2, '0')}/${time.year}';
    }
    if (ago.inDays > 0) {
      return arabic ? 'منذ ${ago.inDays} يوم' : '${ago.inDays}d ago';
    }
    if (ago.inHours > 0) {
      return arabic ? 'منذ ${ago.inHours} سا' : '${ago.inHours}h ago';
    }
    if (ago.inMinutes > 0) {
      return arabic ? 'منذ ${ago.inMinutes} د' : '${ago.inMinutes}m ago';
    }
    return arabic ? 'الآن' : 'just now';
  }
}
