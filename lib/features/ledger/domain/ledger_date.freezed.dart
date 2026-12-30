// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ledger_date.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LedgerMonth {

 int get year; int get month;
/// Create a copy of LedgerMonth
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerMonthCopyWith<LedgerMonth> get copyWith => _$LedgerMonthCopyWithImpl<LedgerMonth>(this as LedgerMonth, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerMonth;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerMonth&&(identical(other.year, _this.year) || other.year == _this.year)&&(identical(other.month, _this.month) || other.month == _this.month));
}


@override
int get hashCode {
  final _this = this as LedgerMonth;
  return Object.hash(runtimeType,_this.year,_this.month);
}

@override
String toString() {
  final _this = this as LedgerMonth;
  return 'LedgerMonth(year: ${_this.year}, month: ${_this.month})';
}


}

/// @nodoc
abstract mixin class $LedgerMonthCopyWith<$Res>  {
  factory $LedgerMonthCopyWith(LedgerMonth value, $Res Function(LedgerMonth) _then) = _$LedgerMonthCopyWithImpl;
@useResult
$Res call({
 int year, int month
});




}
/// @nodoc
class _$LedgerMonthCopyWithImpl<$Res>
    implements $LedgerMonthCopyWith<$Res> {
  _$LedgerMonthCopyWithImpl(this._self, this._then);

  final LedgerMonth _self;
  final $Res Function(LedgerMonth) _then;

/// Create a copy of LedgerMonth
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? year = null,Object? month = null,}) {
  return _then(LedgerMonth(
null == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int,null == month ? _self.month : month // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerMonth].
extension LedgerMonthPatterns on LedgerMonth {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerMonth value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerMonth() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerMonth value)  $default,){
final _that = this;
switch (_that) {
case _LedgerMonth():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerMonth value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerMonth() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int year,  int month)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerMonth() when $default != null:
return $default(_that.year,_that.month);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int year,  int month)  $default,) {final _that = this;
switch (_that) {
case _LedgerMonth():
return $default(_that.year,_that.month);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int year,  int month)?  $default,) {final _that = this;
switch (_that) {
case _LedgerMonth() when $default != null:
return $default(_that.year,_that.month);case _:
  return null;

}
}

}

/// @nodoc


class _LedgerMonth extends LedgerMonth {
  const _LedgerMonth(this.year, this.month): super._();
  

@override final  int year;
@override final  int month;

/// Create a copy of LedgerMonth
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerMonthCopyWith<_LedgerMonth> get copyWith => __$LedgerMonthCopyWithImpl<_LedgerMonth>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerMonth&&(identical(other.year, year) || other.year == year)&&(identical(other.month, month) || other.month == month));
}


@override
int get hashCode {
    return Object.hash(runtimeType,year,month);
}

@override
String toString() {
    return 'LedgerMonth(year: $year, month: $month)';
}


}

/// @nodoc
abstract mixin class _$LedgerMonthCopyWith<$Res> implements $LedgerMonthCopyWith<$Res> {
  factory _$LedgerMonthCopyWith(_LedgerMonth value, $Res Function(_LedgerMonth) _then) = __$LedgerMonthCopyWithImpl;
@override @useResult
$Res call({
 int year, int month
});




}
/// @nodoc
class __$LedgerMonthCopyWithImpl<$Res>
    implements _$LedgerMonthCopyWith<$Res> {
  __$LedgerMonthCopyWithImpl(this._self, this._then);

  final _LedgerMonth _self;
  final $Res Function(_LedgerMonth) _then;

/// Create a copy of LedgerMonth
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? year = null,Object? month = null,}) {
  return _then(_LedgerMonth(
null == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int,null == month ? _self.month : month // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
