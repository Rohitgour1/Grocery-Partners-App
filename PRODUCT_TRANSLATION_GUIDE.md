## Product Auto-Translation Feature Integration Guide

This guide explains how to integrate the AI Translation feature into your eMarket Partner app.

### Overview

The product auto-translation feature uses your backend API to automatically translate product information to different languages using AI.

**API Endpoint:** `languages/translate-empty`  
**API Name in Code:** `ApiAndParams.apiProductAutoTranslation`

### Request Structure

```json
{
  "target_language": "en",
  "data": {
    "name": "tomato english",
    "description": "<p>tomato english </p>",
    "manufacturer": "tomato english",
    "meta_title": "tomato english",
    "meta_keywords": "tomato english",
    "schema_markup": "tomato english",
    "meta_description": "tomato english",
    "tags": "Fresh Capsicum"
  }
}
```

### Files Created

1. **lib/repositories/productTranslationApi.dart**
   - Repository class for API calls
   - Handles the HTTP request to the backend

2. **lib/provider/productTranslationProvider.dart**
   - Provider for state management
   - Manages translation state and data
   - Handles loading, success, and error states

3. **lib/helper/utils/productTranslationHelper.dart**
   - Helper utility for translation functionality
   - Methods to prepare translation data
   - Methods to get language codes from session

4. **lib/helper/utils/productTranslationExample.dart**
   - Example widget showing how to use the feature
   - Contains two usage examples

### Setup Instructions

#### Step 1: Add Provider to your main.dart

```dart
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/provider/productTranslationProvider.dart';
import 'package:project/repositories/productTranslationApi.dart';

void main() async {
  // ... existing code ...

  runApp(
    MultiProvider(
      providers: [
        // ... existing providers ...
        ChangeNotifierProvider(
          create: (context) => ProductTranslationProvider(
            repository: ProductTranslationRepository(),
          ),
        ),
      ],
      child: const MyApp(),
    ),
  );
}
```

#### Step 2: Use in Your Product Add/Edit Screen

```dart
import 'package:project/provider/productTranslationProvider.dart';
import 'package:project/helper/utils/productTranslationHelper.dart';

// Inside your widget
ElevatedButton(
  onPressed: () async {
    // Prepare translation data
    Map<String, dynamic> translationData = ProductTranslationHelper.prepareTranslationData(
      name: nameController.text,
      description: descriptionController.text,
      manufacturer: manufacturerController.text,
      metaTitle: metaTitleController.text,
      metaKeywords: metaKeywordsController.text,
      schemaMarkup: schemaMarkupController.text,
      metaDescription: metaDescriptionController.text,
      tags: tagsController.text,
    );

    // Get target language code
    String targetLanguage = ProductTranslationHelper.getDefaultLanguageCode();

    // Call translation
    bool success = await context.read<ProductTranslationProvider>().translateProduct(
      targetLanguage: targetLanguage,
      translationData: translationData,
      context: context,
    );

    if (success) {
      // Access translated data
      Map<String, dynamic> translated = context.read<ProductTranslationProvider>().translatedData;
      // Use translated data in your form
    }
  },
  child: const Text("Auto-Translate"),
)
```

### API State Management

The provider automatically manages the state:

```dart
enum ProductTranslationState {
  initial,    // Not started
  loading,    // API call in progress
  loaded,     // Successfully loaded
  error,      // Error occurred
}

// Access the state
var provider = context.read<ProductTranslationProvider>();
if (provider.state == ProductTranslationState.loaded) {
  // Translation successful
  Map<String, dynamic> data = provider.translatedData;
}
```

### Helper Methods

#### Get Default Language Code

```dart
String languageCode = ProductTranslationHelper.getDefaultLanguageCode();
// Returns the currently selected system language code, e.g., "en", "es", "fr"
```

#### Prepare Translation Data

```dart
Map<String, dynamic> data = ProductTranslationHelper.prepareTranslationData(
  name: "tomato",
  description: "<p>A fresh tomato</p>",
  manufacturer: "Local Farm",
  metaTitle: "Fresh Tomato",
  metaKeywords: "tomato, fresh, vegetable",
  schemaMarkup: "...",
  metaDescription: "Fresh tomato from local farm",
  tags: "Fresh Vegetables",
);
```

#### Access Translated Fields

```dart
String translatedName = context.read<ProductTranslationProvider>().getTranslatedField(ApiAndParams.name);
String translatedDesc = context.read<ProductTranslationProvider>().getTranslatedField(ApiAndParams.description);
```

### Error Handling

The provider automatically shows messages for success/error:

```dart
// In the provider, errors are handled as:
// - Success: showMessage(context, message, MessageType.success)
// - Warning: showMessage(context, message, MessageType.warning)
// - Error: showMessage(context, message, MessageType.error)
```

### Example Complete Implementation

See `lib/helper/utils/productTranslationExample.dart` for a complete working example.

### Parameters Added to apiAndParams.dart

- `targetLanguage`: String parameter name "target_language" for the target language code

### Translation Data Fields

The following fields can be translated:

- `name`: Product name
- `description`: Product description (supports HTML)
- `manufacturer`: Manufacturer name
- `meta_title`: SEO meta title
- `meta_keywords`: SEO keywords
- `schema_markup`: Schema markup
- `meta_description`: SEO meta description
- `tags`: Product tags/categories

### Notes

1. The `target_language` should be a valid language code from your system (e.g., "en", "es", "fr", "de")
2. The language code is retrieved from the session: `SessionManager.keySelectedLanguageCode`
3. Empty fields will default to empty strings
4. The API response is automatically parsed and stored in `translatedData`
5. All error handling and user messages are built-in

### Testing

You can test the implementation using the example widget:

```dart
// Navigate to the example screen
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => const ProductTranslationExample(),
  ),
);
```
