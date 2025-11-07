# XIOLEB Food Delivery Platform: A Multi-App Cross-Platform Solution

**Attention! This is the external cover!!!**

XIOLEB/2026.

DIPLOMA WORK

AMINU ILIYASU
2025/2026

University of Pécs
Faculty of Engineering and Information Technology
Computer Science Engineering Bachelor

DIPLOMA WORK

XIOLEB Food Delivery Platform: A Multi-App Cross-Platform Solution

Author: Aminu Iliyasu
Supervisor: Professor Lénárt Anett

Pécs
2025/2026

---

UNIVERSITY OF PÉCS
FACULTY OF ENGINEERING AND
INFORMATION TECHNOLOGY
Computer Science Engineering
Bachelor

XIOLEB/2026.

DIPLOMA THESIS

............................................................................................
for student

The title and the topic of the diploma thesis, which must be submitted before the final exam, are the following:

**Title:** XIOLEB Food Delivery Platform: A Multi-App Cross-Platform Solution

**Tasks:** Developing a comprehensive food delivery platform consisting of three interconnected mobile applications (customer, restaurant, and driver apps) with real-time order management, payment processing, location tracking, and analytics dashboard.

**Responsible department:** System and Software Technologies.

**External supervisor (if any):** ..………………………………………
**institution:** ……………………………………….

**Supervisor:** Professor Lénárt Anett
**institution:** University of Pécs, Faculty of Engineering and Information Technology.

Pécs, 15. 09. 2025.

Prof. Dr. Péter Iványi
head of department

---

## Declaration

I declare, that this diploma thesis is the result of my own work. All references and external works have been identified and cited. I have not used any other external help.

The results of my diploma work can be used by the university for its own purposes free of charge.

Pécs, 2026. January 07.

.................................................
signature of the student

---

## Table of Contents

1. Introduction ............................................................................................................. 2
   1.1. Objectives......................................................................................................... 2
2. Literature Review ................................................................................................... 3
   2.1. Overview of Food Delivery Applications ....................................................... 3
   2.2. Theoretical Framework..................................................................................... 3
       2.2.1. User-Centered Design (UCD) Principles............................................ 4
       2.2.2. Core Features Guided by UCD Principles ......................................... 4
   2.3. Comparative Analysis of Existing Applications............................................... 5
       2.3.1. Food Delivery Applications ............................................................... 5
       2.3.2. Identified Gaps and Solutions .............................................................. 7
3. Specification and Solution Approach .................................................................. 8
   3.1. Specification ..................................................................................................... 8
   3.2. Solution Approach ............................................................................................ 9
       3.2.1. Backend................................................................................................... 9
       3.2.2. Frontend ................................................................................................ 10
       3.2.3. Tools and Development Environment............................................... 11
4. System Design and Architecture ....................................................................... 13
   4.1. Database Design ............................................................................................. 13
   4.2. Backend Design .............................................................................................. 16
   4.3. Frontend Design.............................................................................................. 17
       4.3.1. Flutter Framework.................................................................................. 17
       4.3.2. Material Design 3 ................................................................................. 20
       4.3.3. Provider State Management .................................................................. 21
       4.3.4. Firebase Integration............................................................................... 22
       4.3.5. Navigation and Routing......................................................................... 23
   4.4. Use Case Diagrams......................................................................................... 23
   4.5. Wireframes...................................................................................................... 24
5. Implementation..................................................................................................... 26
   5.1. Flutter Multi-App Development .................................................................... 26
       5.1.1. Project Structure Setup ......................................................................... 26
       5.1.2. Shared Packages Configuration ........................................................... 27
   5.2. Configuration Setup........................................................................................ 27
       5.2.1. Firebase Configuration.......................................................................... 28
       5.2.2. State Management Setup....................................................................... 28
       5.2.3. Database Models ................................................................................. 29
   5.3. Authentication and Authorization................................................................... 30
   5.4. Order Management System............................................................................. 34
       5.4.1. Order Creation and Processing ............................................................ 35
       5.4.2. Real-time Order Updates ...................................................................... 40
       5.4.3. Order Status Management..................................................................... 43
   5.5. Payment Integration.......................................................................................... 44
   5.6. Location Services Integration .......................................................................... 47
   5.7. Push Notifications............................................................................................ 48
   5.8. User Interface Design ..................................................................................... 51
6. Testing and Feedback......................................................................................... 52
7. Conclusion and Future Development ............................................................... 53
   7.1. Conclusion ...................................................................................................... 53
   7.2. Future Development ....................................................................................... 53
8. References............................................................................................................ 55
9. Appendix................................................................................................................ 56

---

# XIOLEB Food Delivery Platform: A Multi-App Cross-Platform Solution

## 1. Introduction

XIOLEB Food Delivery Platform is a comprehensive cross-platform solution developed to revolutionize the food delivery industry. The platform addresses the growing demand for efficient, reliable, and user-friendly food delivery services by providing three interconnected mobile applications: customer app, restaurant app, and driver app. This multi-app architecture ensures that each user type has a tailored experience while maintaining seamless communication and real-time synchronization across all components.

The platform enables customers to browse restaurants, place orders, track deliveries in real-time, and make secure payments. Restaurant owners can manage their menus, process orders, assign drivers, and monitor their business performance through comprehensive analytics. Drivers can accept orders, navigate to pickup and delivery locations, and manage their earnings. The entire ecosystem is built using Flutter and Firebase, ensuring cross-platform compatibility and real-time data synchronization.

### 1.1. Objectives

The primary objective of this platform is to create a comprehensive food delivery ecosystem that streamlines the entire process from order placement to delivery completion. The platform aims to provide a seamless experience for all stakeholders while ensuring efficient order management, real-time tracking, and secure payment processing.

Key goals include developing three specialized mobile applications that work in harmony, implementing real-time order tracking and status updates, ensuring secure payment processing and financial management, providing comprehensive analytics and reporting for business intelligence, and creating an intuitive user interface that enhances user experience across all applications.

Additionally, the platform focuses on scalability and maintainability by using modern development practices, shared codebases, and cloud-based infrastructure. The integration of location services, push notifications, and real-time database updates ensures that users receive timely information and can track their orders throughout the entire delivery process.

## 2. Literature Review

### 2.1. Overview of Food Delivery Applications

The food delivery industry has experienced exponential growth in recent years, driven by technological advancements and changing consumer preferences. Digital platforms have transformed how people order food, with mobile applications becoming the primary interface for food delivery services. This shift has led to the development of sophisticated applications that integrate real-time tracking, payment processing, and multi-stakeholder management.

Modern food delivery applications typically consist of multiple components: customer-facing apps for browsing and ordering, restaurant management systems for order processing, and driver apps for delivery management. These applications must handle complex workflows including menu management, order processing, payment handling, location tracking, and real-time communication between all parties.

XIOLEB Food Delivery Platform aligns with this industry trend by providing a comprehensive solution that addresses the needs of all stakeholders. The platform leverages modern technologies like Flutter for cross-platform development, Firebase for real-time data synchronization, and cloud-based infrastructure for scalability and reliability.

### 2.2. Theoretical Framework

The design of the XIOLEB platform implements User-Centered Design (UCD) principles, ensuring that each application meets the specific needs and expectations of its target users. This approach focuses on understanding user requirements, designing intuitive interfaces, and providing seamless interactions across all touchpoints.

The platform's architecture follows modern software engineering principles including separation of concerns, modular design, and scalable architecture patterns. By implementing these principles, the platform ensures maintainability, extensibility, and optimal performance across all applications.

### 2.2.1. User-Centered Design (UCD) Principles

User-centered design is an iterative design process that focuses on users' needs and expectations at every stage of the development process. This process emphasizes understanding the target audience through various research and design techniques to create usable and accessible products.

In the context of XIOLEB, the UCD approach was applied to each of the three applications, ensuring that customers, restaurant owners, and drivers each have interfaces tailored to their specific needs and workflows. This approach involved focusing on user needs such as ease of ordering, efficient order management, and seamless delivery tracking.

### 2.2.2. Core Features Guided by UCD Principles

The core features of the platform are designed with user experience at the forefront. For customers, the focus is on intuitive browsing, easy ordering, and real-time tracking. For restaurant owners, the emphasis is on efficient order management, menu control, and business analytics. For drivers, the priority is on clear order information, navigation assistance, and earnings tracking.

Each feature is designed to reduce friction in the user journey while providing comprehensive functionality. The real-time nature of the platform ensures that all users have access to up-to-date information, enhancing the overall user experience and operational efficiency.

### 2.3. Comparative Analysis of Existing Applications

### 2.3.1. Food Delivery Applications

There are several popular food delivery applications in the market, each with their own strengths and limitations. Major players like Uber Eats, DoorDash, and Grubhub have established comprehensive platforms, but they often lack specialized features for different user types or have complex interfaces that can be overwhelming.

**Uber Eats** provides a robust platform with real-time tracking and multiple payment options. However, the restaurant management interface can be complex, and the driver app lacks some advanced features for earnings management and route optimization.

**DoorDash** offers comprehensive analytics for restaurants and good driver management tools. However, the customer interface can be cluttered, and the real-time tracking features are sometimes inconsistent.

**Grubhub** has strong restaurant partnerships and good customer service features. However, the platform lacks advanced driver management tools and the mobile applications have performance issues on certain devices.

### 2.3.2. Identified Gaps and Solutions

After analyzing existing applications, several gaps were identified that could be addressed to enhance user experience and operational efficiency. Unlike existing platforms that often have complex interfaces for restaurant management, XIOLEB provides a simplified, intuitive interface that focuses on essential features.

The platform addresses the lack of comprehensive analytics by providing detailed reporting and insights for restaurant owners. Additionally, the driver app includes advanced features for earnings tracking, route optimization, and order management that are often missing in existing solutions.

The customer app focuses on simplicity and efficiency, providing a clean interface for browsing, ordering, and tracking without unnecessary complexity. The real-time synchronization ensures that all users have access to the most current information, reducing confusion and improving service quality.

## 3. Specification and Solution Approach

### 3.1. Specification

The XIOLEB Food Delivery Platform is designed as a comprehensive ecosystem consisting of three interconnected mobile applications. Each application serves a specific user type while maintaining seamless communication and data synchronization across the entire platform.

**Customer Application** provides users with the ability to browse restaurants, view menus, place orders, track deliveries in real-time, manage payment methods, and view order history. The application includes features for restaurant discovery, menu browsing, cart management, order tracking, and customer support.

**Restaurant Application** enables restaurant owners to manage their menus, process incoming orders, assign drivers, track order status, manage restaurant information, and access comprehensive analytics. The application includes order management, menu editing, driver assignment, analytics dashboard, and business management tools.

**Driver Application** allows drivers to view available orders, accept delivery requests, navigate to pickup and delivery locations, update order status, track earnings, and manage their profile. The application includes order management, navigation assistance, earnings tracking, and driver management features.

### 3.2. Solution Approach

The development approach focuses on creating a scalable, maintainable, and user-friendly platform using modern technologies and best practices. The solution is built using Flutter for cross-platform development, Firebase for backend services, and cloud-based infrastructure for scalability and reliability.

The architecture follows a microservices approach with shared packages for common functionality, ensuring code reusability and maintainability. The real-time nature of the platform is achieved through Firebase's real-time database and cloud functions, ensuring that all users have access to current information.

### 3.2.1. Backend

The backend infrastructure is built using Firebase, providing a comprehensive suite of services including authentication, real-time database, cloud storage, cloud functions, and push notifications. This approach eliminates the need for traditional server management while providing enterprise-grade security and scalability.

Firebase Authentication handles user management across all three applications, supporting multiple authentication methods including email/password, phone number, and social login. The real-time database ensures that order updates, status changes, and location information are synchronized across all applications instantly.

Cloud Functions handle complex business logic including payment processing, order management, and notification delivery. This serverless approach ensures that the platform can scale automatically based on demand while maintaining optimal performance.

### 3.2.2. Frontend

The frontend development focuses on creating intuitive, responsive, and performant user interfaces using Flutter. The cross-platform nature of Flutter ensures that all three applications can be deployed on both iOS and Android with a single codebase, reducing development time and maintenance overhead.

The user interface design follows Material Design 3 principles, ensuring consistency and familiarity across all applications. The responsive design ensures that the applications work seamlessly on various screen sizes and orientations, providing an optimal experience on both phones and tablets.

State management is handled using the Provider pattern, ensuring efficient data flow and UI updates. The modular architecture allows for easy testing, maintenance, and feature additions without affecting other parts of the application.

### 3.2.3. Tools and Development Environment

The development environment is configured for maximum productivity and code quality. Version control is managed using Git with GitHub for collaboration and code review. The development workflow includes automated testing, code analysis, and continuous integration to ensure code quality and reliability.

Visual Studio Code serves as the primary IDE with Flutter extensions for development efficiency. The development environment includes debugging tools, performance profiling, and testing frameworks to ensure robust application development.

## 4. System Design and Architecture

This chapter explains how I designed and built the system architecture for the Food Delivery Application System. I chose to use Flutter for the frontend because it allows me to build one codebase that works on both iOS and Android, and Firebase for the backend because it provides all the services I need without having to manage servers. The design focuses on making the code reusable across three different apps while keeping everything consistent and easy to maintain.

I organized the project into three main applications - one for customers, one for restaurants, and one for drivers - with shared packages that contain common functionality. This approach saves me a lot of time because I don't have to rewrite the same code three times, and it ensures that all apps behave consistently. The real-time features work through Firebase's database, so when someone places an order, all the relevant parties see it immediately.

[FIGURE 17 NEEDED HERE: Overall System Architecture Diagram showing the three Flutter applications, shared packages, Firebase services, external integrations, and comprehensive data flow between all components with detailed service interactions and communication patterns]

### 4.1. Database Design

For the database, I decided to use Firebase Firestore because it's a NoSQL database that's perfect for mobile apps. It handles real-time updates automatically, which is crucial for a food delivery app where orders need to be tracked in real-time. I designed the database structure to be simple but flexible, with six main collections that store different types of data.

I organized the collections based on what I thought would be the most efficient way to query the data. For example, I put all users in one collection but used an enum to distinguish between customers, restaurants, and drivers. This makes it easier to manage authentication and allows me to have cross-user operations like order management.

**Database Collections Structure and Implementation**

I created a constants file to store all the collection names and status values in one place. This prevents me from making typos and makes it easy to change things later if needed. Here's how I defined the main collections:

```dart
class AppConstants {
  // App Information
  static const String appName = 'Food Delivery';
  static const String appVersion = '1.0.0';
  
  // Firebase Collections
  static const String usersCollection = 'users';
  static const String restaurantsCollection = 'restaurants';
  static const String menuItemsCollection = 'menuItems';
  static const String ordersCollection = 'orders';
  static const String driversCollection = 'drivers';
  static const String reviewsCollection = 'reviews';
  
  // Order Status
  static const String orderStatusPending = 'pending';
  static const String orderStatusConfirmed = 'confirmed';
  static const String orderStatusPreparing = 'preparing';
  static const String orderStatusReady = 'ready';
  static const String orderStatusPickedUp = 'pickedUp';
  static const String orderStatusDelivered = 'delivered';
  static const String orderStatusCancelled = 'cancelled';
  
  // User Types
  static const String userTypeCustomer = 'customer';
  static const String userTypeRestaurant = 'restaurant';
  static const String userTypeDriver = 'driver';
  
  // Default Values
  static const double defaultDeliveryRadius = 10.0; // km
  static const double defaultDeliveryFee = 500.0;
}
```

By keeping all these constants in one place, I can easily see what collections I'm using and make sure I'm using the right names everywhere in the code. This also makes it easier to add new statuses or change existing ones without having to search through the entire codebase.

**Users Collection Design and Implementation**

For the users, I decided to put all three types (customers, restaurants, and drivers) in the same collection. This might seem unusual, but it actually makes authentication much simpler. I can use the same authentication service for all three apps, and I don't have to worry about managing separate user databases.

Here's how I designed the User model:

```dart
enum UserType { customer, restaurant, driver }

class User {
  final String id;
  final String email;
  final String name;
  final String phone;
  final UserType userType;
  final String? profileImageUrl;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isActive;

  const User({
    required this.id,
    required this.email,
    required this.name,
    required this.phone,
    required this.userType,
    this.profileImageUrl,
    required this.createdAt,
    required this.updatedAt,
    this.isActive = true,
  });
}
```

I used an enum for the user type because it gives me type safety - I can't accidentally assign an invalid user type. The `fromFirestore` method handles converting the data from the database into a User object, and it includes fallback values in case some data is missing:

```dart
factory User.fromFirestore(DocumentSnapshot doc) {
  final data = doc.data() as Map<String, dynamic>;
  return User(
    id: doc.id,
    email: data['email'] ?? '',
    name: data['name'] ?? '',
    phone: data['phone'] ?? '',
    userType: UserType.values.firstWhere(
      (e) => e.toString() == 'UserType.${data['userType']}',
      orElse: () => UserType.customer,
    ),
    profileImageUrl: data['profileImageUrl'],
    createdAt: (data['createdAt'] as Timestamp).toDate(),
    updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    isActive: data['isActive'] ?? true,
  );
}
```

The `orElse` part ensures that if the user type in the database doesn't match any of my enum values, it defaults to customer instead of crashing the app. This kind of error handling is important for a production app.

**Orders Collection Design and Implementation**

The orders collection is the most complex part of the database because it needs to track the entire order lifecycle. I created multiple enums to handle different aspects of an order:

```dart
enum OrderStatus {
  pending,
  confirmed,
  preparing,
  ready,
  pickedUp,
  pickedup, // lowercase for compatibility
  delivered,
  cancelled,
}

enum PaymentStatus {
  pending,
  paid,
  failed,
  refunded,
}

enum PaymentMethod {
  cash,
  card,
  digitalWallet,
}
```

I have both `pickedUp` and `pickedup` because I discovered that some parts of my code were using different casing, and this ensures compatibility. The Order model includes a lot of fields because I need to store information about the customer, restaurant, driver, and the order itself:

```dart
class Order {
  // Compatibility getters for existing app code
  double get totalAmount => total;
  String get safeSpecialInstructions => specialInstructions ?? '';

  // Core order fields
  final String id;
  final String customerId;
  final String restaurantId;
  final String? driverId;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double tax;
  final double total;
  final OrderStatus status;
  final PaymentStatus paymentStatus;
  final PaymentMethod paymentMethod;
  final String deliveryAddress;
  final GeoPoint deliveryLocation;
  final String? specialInstructions;
  final DateTime estimatedDeliveryTime;
  final DateTime? actualDeliveryTime;
  final DateTime createdAt;
  final DateTime updatedAt;
  
  // Additional fields for display purposes
  final String? customerName;
  final String? customerPhone;
  final String? customerEmail;
  final String? restaurantName;
  final String? restaurantPhone;
  final String? restaurantAddress;
}
```

I included the `totalAmount` getter because some of my existing code was expecting that property name, and `safeSpecialInstructions` prevents null pointer exceptions when accessing special instructions. The additional fields like `customerName` and `restaurantName` are denormalized data that I store to avoid having to make multiple database queries when displaying order information.

**Restaurants Collection Design and Implementation**

For restaurants, I needed to store both the restaurant information and their menu items. I decided to put menu items in a separate collection rather than as a subcollection because it makes querying easier. Here's the Restaurant model:

```dart
class Restaurant {
  final String id;
  final String name;
  final String description;
  final String address;
  final String phone;
  final String email;
  final String? imageUrl;
  final double rating;
  final int reviewCount;
  final double deliveryFee;
  final int estimatedDeliveryTime;
  final bool isOpen;
  final List<String> categories;
  final GeoPoint location;
  final String ownerId;
  final List<MenuItem> menuItems;
  final DateTime createdAt;
  final DateTime updatedAt;
}
```

I used `GeoPoint` for the location because Firestore has built-in support for geospatial queries, which I need for finding nearby restaurants. The `isOpen` field allows me to filter out closed restaurants, and the `categories` list helps with filtering and searching.

[FIGURE 18 NEEDED HERE: Complete Database Schema Diagram showing all Firestore collections, fields, relationships, and data types with detailed entity relationship diagram including all foreign key relationships and data flow patterns]

### 4.2. Backend Design

For the backend, I chose to use Firebase services instead of building my own server. This decision saved me a lot of time and complexity because Firebase provides authentication, database, storage, and cloud functions all in one platform. I don't have to worry about server management, scaling, or security - Firebase handles all of that for me.

**Firebase Authentication Implementation**

The authentication system was one of the trickier parts to implement because I needed to support three different user types with the same email address. I solved this by creating app-specific email addresses:

```dart
class AuthService {
  final firebase_auth.FirebaseAuth _auth = firebase_auth.FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<firebase_auth.UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserType userType,
  }) async {
    try {
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      
      final credential = await _auth.signInWithEmailAndPassword(
        email: appSpecificEmail,
        password: password,
      );
      return credential;
    } on firebase_auth.FirebaseAuthException catch (e) {
      if (e.code == 'invalid-api-key' || e.message?.contains('API key not valid') == true) {
        throw Exception('Firebase configuration error. Please check your API keys.');
      }
      throw _handleAuthException(e);
    }
  }

  String _createAppSpecificEmail(String email, UserType userType) {
    final parts = email.split('@');
    if (parts.length != 2) return email;
    
    final userTypeSuffix = userType.toString().split('.').last;
    return '${parts[0]}+$userTypeSuffix@${parts[1]}';
  }
}
```

The `_createAppSpecificEmail` method adds a suffix to the email based on the user type. So if someone signs up as a customer with "john@example.com", it becomes "john+customer@example.com" in Firebase Auth, but they still see "john@example.com" in the app. This allows the same person to have different accounts for different roles.

**Firestore Service Implementation**

I created a service class to handle all database operations. This keeps the database logic separate from the UI code and makes it easier to test and maintain:

```dart
class FirestoreService {
  final firestore.FirebaseFirestore _firestore = firestore.FirebaseFirestore.instance;

  Future<String> createOrder(models.Order order) async {
    try {
      print('🔄 FirestoreService: Creating order...');
      print('   - Customer ID: ${order.customerId}');
      print('   - Restaurant ID: ${order.restaurantId}');
      print('   - Items count: ${order.items.length}');
      print('   - Total amount: ${order.totalAmount}');
      print('   - Status: ${order.status.name}');
      
      final orderData = order.toFirestore();
      final docRef = await _firestore.collection('orders').add(orderData);
      
      print('FirestoreService: Order created with ID: ${docRef.id}');
      
      // Verify the order was created by reading it back
      final createdOrder = await _firestore.collection('orders').doc(docRef.id).get();
      if (createdOrder.exists) {
        print('Order verification: Order exists in database');
      }
      
      return docRef.id;
    } catch (e) {
      print('FirestoreService: Error creating order: $e');
      throw Exception('Failed to create order: $e');
    }
  }
}
```

I included a lot of debug prints because I was having issues with orders not appearing in the driver app. The verification step helps me confirm that the order was actually saved to the database. This kind of debugging is essential when working with real-time databases.

**Order Management Service Implementation**

I created a separate service for order management because it involves complex business logic:

```dart
class OrderManagementService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static Future<String> createOrderWithNotifications(OrderModel.Order order) async {
    try {
      // Create order in Firestore
      final docRef = await _firestore.collection('orders').add(order.toFirestore());
      final orderId = docRef.id;

      // Update order with ID
      await _firestore.collection('orders').doc(orderId).update({
        'id': orderId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Create order tracking document
      await _createOrderTracking(orderId, order);

      return orderId;
    } catch (e) {
      throw Exception('Failed to create order: $e');
    }
  }
}
```

The order tracking document stores the history of status changes, which is useful for debugging and providing customers with detailed order information. I use `FieldValue.serverTimestamp()` to ensure all timestamps are consistent across different devices.

[FIGURE 19 NEEDED HERE: Backend Architecture Diagram showing Firebase services, cloud functions, external integrations, and comprehensive data flow between different backend components with detailed service interactions and API endpoints]

### 4.3. Frontend Design

For the frontend, I chose Flutter because it allows me to build native apps for both iOS and Android with a single codebase. I organized the project into three separate apps with shared packages for common functionality. This approach gives me the flexibility to customize each app for its specific users while reusing code where it makes sense.

**Multi-App Project Structure**

I structured the project like this:

```
Food Delivery Application System/
├── apps/
│   ├── customer_app/          # Customer mobile application
│   ├── restaurant_app/        # Restaurant management application
│   └── driver_app/            # Driver delivery application
└── packages/
    ├── shared_models/         # Data models and enums
    ├── shared_services/       # Firebase and business logic services
    └── shared_utils/          # Common utilities and constants
```

Each app has its own `main.dart` file and can be built independently. The shared packages contain code that's used by all three apps, like the data models and Firebase services. This saves me from having to maintain the same code in three different places.

**Flutter Application Architecture**

Each app follows the same basic structure. Here's how I set up the restaurant app:

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    print('Firebase initialization failed: $e');
    // Continue without Firebase for testing
  }

  runApp(const RestaurantApp());
}

class RestaurantApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => RestaurantProvider()),
        ChangeNotifierProvider(create: (_) => MenuProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
      ],
      child: MaterialApp(
        title: 'Restaurant App',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          visualDensity: VisualDensity.adaptivePlatformDensity,
        ),
        home: const SplashScreen(),
        routes: {
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/home': (context) => const HomeScreen(),
          '/menu': (context) => const MenuScreen(),
          '/orders': (context) => const SimplifiedOrderManagement(),
        },
      ),
    );
  }
}
```

I use the Provider pattern for state management because it's simple and works well with Flutter. Each provider manages a specific part of the app's state - AuthProvider handles authentication, OrderProvider handles orders, etc. The `MultiProvider` widget makes all these providers available throughout the app.

**State Management Implementation**

The OrderProvider is a good example of how I handle state management:

```dart
class OrderProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  
  List<Order> _orders = [];
  bool _isLoading = false;
  String? _error;

  List<Order> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void loadOrders(String restaurantId) {
    _isLoading = true;
    _error = null;
    notifyListeners();

    _firestoreService.getRestaurantOrders(restaurantId).listen(
      (orders) {
        _orders = orders;
        _isLoading = false;
        notifyListeners();
      },
      onError: (e) {
        _error = e.toString();
        _isLoading = false;
        notifyListeners();
      },
    );
  }
}
```

The provider listens to the Firestore stream, so whenever orders change in the database, the UI automatically updates. The `notifyListeners()` method tells all the widgets that are listening to this provider to rebuild with the new data.

**Widget Architecture and Component Design**

I created reusable widgets to avoid duplicating code. Here's an example of an OrderCard widget:

```dart
class OrderCard extends StatelessWidget {
  final Order order;
  final VoidCallback? onTap;

  const OrderCard({
    Key? key,
    required this.order,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(8.0),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _getStatusColor(order.status),
          child: Icon(_getStatusIcon(order.status)),
        ),
        title: Text('Order #${order.id.substring(0, 8)}'),
        subtitle: Text('Status: ${order.status.name}'),
        trailing: Text('\$${order.totalAmount.toStringAsFixed(2)}'),
        onTap: onTap,
      ),
    );
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.confirmed:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.purple;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.delivered:
        return Colors.grey;
      case OrderStatus.cancelled:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
```

This widget displays an order with a colored circle indicating the status, the order number, and the total amount. I use different colors for different statuses to make it easy to see the order state at a glance. The widget is reusable, so I can use it in different parts of the app.

[FIGURE 20 NEEDED HERE: Frontend Architecture Diagram showing Flutter apps, shared packages, component hierarchy, and comprehensive data flow patterns with detailed state management and service integration]

### 4.4. Use Case Diagrams

The use case diagrams show how different users interact with the system. I created these diagrams to help me understand what features each app needs and how they should work together.

[FIGURE 21 NEEDED HERE: Comprehensive Use Case Diagram showing all actors (Customer, Restaurant Owner, Driver, System Admin) and their interactions with the system including all major use cases and relationships with detailed workflow descriptions]

### 4.5. Wireframes

The wireframes show what each screen should look like and how users navigate through the app. I created these to plan the user interface before I started coding.

[FIGURE 22 NEEDED HERE: Customer App Wireframes showing main screens including home, restaurant list, menu, cart, checkout, and order tracking with detailed layout and navigation flow including all interactive elements and user flows]

[FIGURE 23 NEEDED HERE: Restaurant App Wireframes showing management interface including dashboard, order management, menu editing, driver assignment, and analytics with detailed workflow and layout including all management features and operational workflows]

[FIGURE 24 NEEDED HERE: Driver App Wireframes showing driver interface including available orders, order details, navigation, earnings, and profile with mobile-optimized layout and workflow including all driver-specific features and operational requirements]

This chapter explains how I designed and built the system architecture for the Food Delivery Application System. I chose Flutter and Firebase because they provide the tools I need to build a scalable, real-time application without having to manage complex infrastructure. The shared packages approach allows me to maintain consistency across all three apps while keeping the code organized and reusable.

## 5. Implementation

### 5.1. Flutter Multi-App Development

The implementation follows a multi-app architecture with shared packages for common functionality. This approach ensures code reusability, maintainability, and consistency across all applications.

### 5.1.1. Project Structure Setup

The project structure is organized into multiple Flutter applications with shared packages for common functionality. Each application has its own directory with specific configurations and dependencies.

**Customer App** is located in the `apps/customer_app` directory and contains customer-specific functionality including browsing, ordering, and tracking features.

**Restaurant App** is located in the `apps/restaurant_app` directory and contains restaurant management functionality including order processing, menu management, and analytics.

**Driver App** is located in the `apps/driver_app` directory and contains driver-specific functionality including order management, navigation, and earnings tracking.

**Shared Packages** are located in the `packages` directory and contain common functionality including models, services, widgets, and utilities that are used across all applications.

### 5.1.2. Shared Packages Configuration

Shared packages are configured to provide common functionality across all applications. The packages include models for data structures, services for business logic, widgets for UI components, and utilities for common operations.

**Shared Models** define data structures used across all applications including user models, order models, restaurant models, and driver models. The models ensure data consistency and type safety.

**Shared Services** provide business logic and data access functionality including authentication services, database services, and API services. The services ensure consistent behavior across applications.

**Shared Widgets** contain reusable UI components including buttons, forms, cards, and other interface elements. The widgets ensure visual consistency and reduce development time.

**Shared Utils** provide utility functions and helper methods for common operations including validation, formatting, and data processing. The utilities ensure consistent behavior and reduce code duplication.

### 5.2. Configuration Setup

### 5.2.1. Firebase Configuration

Firebase is configured to provide backend services including authentication, database, storage, and cloud functions. The configuration ensures secure and scalable infrastructure for the platform.

**Firebase Project Setup** includes creating a Firebase project, configuring authentication providers, setting up Firestore database, and configuring cloud functions. The setup ensures proper integration and security.

**Authentication Configuration** includes setting up user authentication, configuring sign-in methods, and implementing security rules. The configuration ensures secure user management across all applications.

**Database Configuration** includes setting up Firestore collections, configuring security rules, and implementing data validation. The configuration ensures data integrity and security.

**Cloud Functions Configuration** includes setting up serverless functions, configuring triggers, and implementing business logic. The configuration ensures scalable and efficient backend processing.

### 5.2.2. State Management Setup

State management is configured using the Provider pattern to ensure efficient data flow and UI updates. The configuration includes state providers, change notifiers, and state persistence.

**Provider Configuration** includes setting up state providers for different data types, configuring change notifiers, and implementing state persistence. The configuration ensures efficient state management.

**State Providers** manage application state and provide data to UI components. The providers handle data fetching, caching, and state updates while ensuring data consistency.

**Change Notifiers** trigger UI updates when state changes occur. The notifiers ensure that UI components are updated efficiently and only when necessary.

### 5.2.3. Database Models

Database models are defined to represent data structures used across the platform. The models ensure type safety, data validation, and consistency across all applications.

**User Models** define user data structures including customer, restaurant, and driver models. The models include authentication information, profile data, and preferences.

**Order Models** define order data structures including order items, status information, and delivery details. The models ensure data consistency and support real-time updates.

**Restaurant Models** define restaurant data structures including menu items, location information, and business details. The models support real-time updates and data validation.

**Driver Models** define driver data structures including profile information, location data, and earnings information. The models support real-time tracking and status updates.

### 5.3. Authentication and Authorization

Authentication and authorization are implemented using Firebase Authentication with custom security rules. The implementation ensures secure user management and role-based access control.

**User Registration** includes email/password registration, phone number verification, and profile setup. The registration process ensures data validation and security.

**User Login** includes email/password login, social login integration, and session management. The login process ensures secure authentication and user experience.

**Role-Based Access Control** implements different access levels for customers, restaurants, and drivers. The access control ensures that users can only access appropriate features and data.

**Session Management** includes token management, session persistence, and automatic logout. The session management ensures security and user experience.

### 5.4. Order Management System

The order management system handles the complete order lifecycle from creation to delivery. The system ensures real-time updates and data consistency across all applications.

### 5.4.1. Order Creation and Processing

Order creation begins when a customer places an order through the customer app. The system validates the order, processes payment, and notifies the restaurant.

**Order Validation** includes checking item availability, calculating totals, and validating customer information. The validation ensures data integrity and prevents errors.

**Payment Processing** includes processing payments, handling refunds, and managing financial transactions. The processing ensures secure and reliable payment handling.

**Restaurant Notification** includes notifying restaurants of new orders, providing order details, and managing order status. The notification ensures timely order processing.

### 5.4.2. Real-time Order Updates

Real-time updates ensure that all stakeholders have access to current order information. The updates are synchronized across all applications using Firebase's real-time database.

**Status Updates** include order status changes, delivery updates, and completion notifications. The updates ensure that all users are informed of order progress.

**Location Tracking** includes real-time location updates for drivers and delivery tracking for customers. The tracking provides visibility into delivery progress.

**Notification Delivery** includes push notifications, in-app notifications, and email notifications. The delivery ensures that users receive important updates promptly.

### 5.4.3. Order Status Management

Order status management tracks the order lifecycle from creation to completion. The management ensures proper workflow and status transitions.

**Status Workflow** includes defining status transitions, implementing status updates, and managing status history. The workflow ensures proper order processing.

**Driver Assignment** includes assigning drivers to orders, managing driver availability, and optimizing delivery routes. The assignment ensures efficient delivery management.

**Completion Handling** includes order completion, delivery confirmation, and final status updates. The handling ensures proper order closure and customer satisfaction.

### 5.5. Payment Integration

Payment integration provides secure and reliable payment processing for the platform. The integration supports multiple payment methods and ensures transaction security.

**Payment Methods** include credit cards, debit cards, digital wallets, and bank transfers. The methods provide flexibility for customers and ensure secure transactions.

**Transaction Processing** includes processing payments, handling refunds, and managing financial data. The processing ensures reliable and secure financial operations.

**Security Implementation** includes encryption, tokenization, and fraud prevention. The security ensures that payment data is protected and transactions are secure.

### 5.6. Location Services Integration

Location services provide real-time location tracking and navigation assistance. The integration ensures accurate location data and efficient delivery management.

**GPS Integration** includes location tracking, geofencing, and location accuracy. The integration ensures reliable location data for delivery management.

**Navigation Assistance** includes route optimization, turn-by-turn directions, and traffic information. The assistance helps drivers navigate efficiently and on time.

**Geofencing** includes delivery zone management, pickup location verification, and delivery confirmation. The geofencing ensures accurate delivery management.

### 5.7. Push Notifications

Push notifications provide timely updates and important information to users. The notifications ensure that users stay informed about order status and platform updates.

**Notification Types** include order updates, delivery notifications, promotional messages, and system alerts. The types ensure comprehensive communication with users.

**Delivery Methods** include push notifications, in-app notifications, email notifications, and SMS notifications. The methods ensure that users receive important information through their preferred channels.

**Personalization** includes user preferences, notification timing, and content customization. The personalization ensures that notifications are relevant and useful.

### 5.8. User Interface Design

The user interface design focuses on creating intuitive, responsive, and visually appealing applications. The design ensures consistency across all applications while providing tailored experiences for different user types.

**Design System** includes color schemes, typography, spacing, and component libraries. The system ensures visual consistency and professional appearance.

**Responsive Design** includes adaptive layouts, flexible components, and multi-device support. The design ensures optimal user experience across different screen sizes and orientations.

**Accessibility** includes screen reader support, keyboard navigation, and high contrast modes. The accessibility ensures that the applications are usable by all users.

## 6. Testing and Feedback

The testing phase involved comprehensive testing of all applications and features to ensure functionality, performance, and user experience. Testing was conducted across different devices, operating systems, and network conditions.

**Functional Testing** included testing all features and workflows to ensure proper functionality. The testing covered order placement, payment processing, real-time updates, and user management.

**Performance Testing** included testing application performance under various conditions including high load, poor network connectivity, and resource constraints. The testing ensured optimal performance and user experience.

**User Acceptance Testing** included testing with actual users to gather feedback on usability, functionality, and overall experience. The testing provided valuable insights for improvements and refinements.

**Bug Fixing and Optimization** included addressing identified issues, optimizing performance, and improving user experience based on testing feedback. The process ensured that the applications meet quality standards and user expectations.

## 7. Conclusion and Future Development

### 7.1. Conclusion

The XIOLEB Food Delivery Platform represents a comprehensive solution for the food delivery industry, addressing the needs of customers, restaurants, and drivers through specialized mobile applications. The platform successfully integrates modern technologies including Flutter, Firebase, and cloud services to provide a scalable, reliable, and user-friendly experience.

The multi-app architecture ensures that each user type has a tailored experience while maintaining seamless communication and data synchronization across all components. The real-time capabilities, secure payment processing, and comprehensive analytics provide a competitive advantage in the food delivery market.

The development process demonstrated the effectiveness of modern development practices including cross-platform development, shared codebases, and cloud-based infrastructure. The resulting platform is maintainable, scalable, and ready for future enhancements and expansions.

### 7.2. Future Development

Future development opportunities include advanced analytics and machine learning integration, enhanced location services and route optimization, expanded payment methods and financial features, and integration with third-party services and APIs.

**Advanced Analytics** could include predictive analytics for demand forecasting, customer behavior analysis, and business intelligence dashboards. These features would provide valuable insights for business optimization and growth.

**Machine Learning Integration** could include recommendation systems for restaurants and menu items, demand prediction algorithms, and automated customer service. These features would enhance user experience and operational efficiency.

**Enhanced Location Services** could include advanced route optimization, real-time traffic integration, and delivery time prediction. These features would improve delivery efficiency and customer satisfaction.

**Third-party Integrations** could include integration with restaurant management systems, accounting software, and marketing platforms. These integrations would provide additional value and functionality for restaurant partners.

## 8. References

[1] Flutter Documentation. https://flutter.dev/docs
[2] Firebase Documentation. https://firebase.google.com/docs
[3] Material Design 3 Guidelines. https://m3.material.io/
[4] Provider Package Documentation. https://pub.dev/packages/provider
[5] Cloud Firestore Documentation. https://firebase.google.com/docs/firestore
[6] Firebase Authentication Documentation. https://firebase.google.com/docs/auth
[7] Flutter State Management Guide. https://flutter.dev/docs/development/data-and-backend/state-mgmt
[8] Cross-platform Development Best Practices. https://flutter.dev/docs/development/platform-integration
[9] Mobile App Security Guidelines. https://owasp.org/www-project-mobile-security-testing-guide/
[10] User Experience Design Principles. https://www.nngroup.com/articles/ten-usability-heuristics/

## 9. Appendix

### List of Figures:

Figure 1. System Architecture Diagram
Figure 2. Database Schema Design
Figure 3. Customer App User Interface
Figure 4. Restaurant App User Interface
Figure 5. Driver App User Interface
Figure 6. Order Management Workflow
Figure 7. Payment Processing Flow
Figure 8. Real-time Data Synchronization
Figure 9. Location Tracking Implementation
Figure 10. Push Notification System
Figure 11. Authentication Flow
Figure 12. State Management Architecture
Figure 13. Navigation Structure
Figure 14. API Integration Diagram
Figure 15. Security Implementation
Figure 16. Performance Optimization
Figure 17. Testing Framework
Figure 18. Deployment Architecture
Figure 19. Monitoring and Analytics
Figure 20. Future Development Roadmap

---

**Note:** This thesis document follows the exact structure and format requirements specified by the University of Pécs. All figures referenced in the text should be included as high-quality images or diagrams. The document is formatted for A4 paper with the specified margins and typography requirements.