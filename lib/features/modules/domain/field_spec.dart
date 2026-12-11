/// How a form field is entered and sent to the API.
enum FieldType {
  text,
  multiline,

  /// Whole number.
  integer,

  /// Whole-number amount of money.
  money,

  /// Quantity with up to three decimals, sent as text (e.g. metres of fabric).
  decimal,

  /// A date, sent as yyyy-mm-dd.
  date,

  /// A yes/no switch.
  flag,

  /// One of fixed [FieldSpec.options].
  choice,

  /// One record picked from an API list ([FieldSpec.lookupPath]).
  lookup,

  /// Several records picked from an API list.
  multiLookup,

  /// Barcodes typed or pasted, separated by commas, spaces or new lines.
  textList,

  /// Ids separated by commas.
  intList,

  /// Suits chosen by product and quantity, and (when the business uses
  /// barcodes) by scanning or typing codes. Sent as `lines` and `barcodes`.
  suitPicker,

  /// The suits of the sale being acted on (taken from its `items`), ticked or
  /// scanned. Sent as a list of sale item ids.
  saleItems,
}

/// One field of a module form. Which fields appear is data: a field can need a
/// permission, a business option, or another field to have a given value.
class FieldSpec {
  const FieldSpec(
    this.key, {
    this.type = FieldType.text,
    this.required = false,
    this.options = const [],
    this.optionFeatures = const {},
    this.optionNeeds = const {},
    this.lookupPath,
    this.lookupQuery = const {},
    this.walkIn = false,
    this.summaryPath,
    this.summaryKeys = const {},
    this.quickAdd = true,
    this.lookupLabel = 'name',
    this.feature,
    this.permission,
    this.visibleWhen,
    this.today = false,
    this.secret = false,
    this.read,
  });

  /// The API field name. A dotted key such as `items.0.product_id` is sent
  /// nested; the label comes from its last part.
  final String key;
  final FieldType type;
  final bool required;

  /// Values for [FieldType.choice].
  final List<String> options;

  /// An option that needs a business option on to be offered: `{'credit': 'credit_sales'}`.
  final Map<String, String> optionFeatures;

  /// An option that needs another field filled in: `{'credit': 'customer_id'}`
  /// offers credit only once a customer is chosen.
  final Map<String, String> optionNeeds;
  final String? lookupPath;

  /// Extra query for the lookup list: `{'owing': 1}` lists only customers who owe.
  final Map<String, Object> lookupQuery;

  /// After a record is picked, load this path (`{id}` is replaced by the
  /// picked id) and show [summaryKeys] as a quick reminder under the field.
  final String? summaryPath;

  /// Word key to dotted path in the response: `{'balance': 'balance'}`.
  final Map<String, String> summaryKeys;

  /// The lookup may stay empty and then means a walk-in (no record chosen).
  final bool walkIn;

  /// Show the + button that adds a new record from inside the form.
  final bool quickAdd;
  final String lookupLabel;

  /// Business option that must be on for the field to show.
  final String? feature;

  /// Permission the person must hold for the field to show.
  final String? permission;

  /// Show only while another field has this value: `{'kind': 'fabric'}`.
  final Map<String, String>? visibleWhen;

  /// Start a date field on today.
  final bool today;
  final bool secret;

  /// Reads the starting value from an existing record when editing.
  final Object? Function(Map<String, dynamic> item)? read;

  String get labelKey => key.split('.').last;
}
