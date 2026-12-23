// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'sync_engine.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SyncState {

 SyncPhase get phase;/// 한 번이라도 끝까지 받았는지. false 이면 "없음" 이라고 단정할 수 없다.
 bool get hasSynced; DateTime? get lastSyncedAt;/// 아직 보내지 못한 항목 수. 같은 항목을 여러 번 고쳐도 1이다.
 int get pendingRecords; bool get isUploading;/// 기기에 있는 동기화 데이터의 주인. 데이터가 없으면 null.
 String? get ownerId;/// 세션이 끊겨, 보내지 못한 변경을 숨긴 채 보관하고 있는지.
 bool get isSuspended;
/// Create a copy of SyncState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SyncStateCopyWith<SyncState> get copyWith => _$SyncStateCopyWithImpl<SyncState>(this as SyncState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SyncState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SyncState&&(identical(other.phase, _this.phase) || other.phase == _this.phase)&&(identical(other.hasSynced, _this.hasSynced) || other.hasSynced == _this.hasSynced)&&(identical(other.lastSyncedAt, _this.lastSyncedAt) || other.lastSyncedAt == _this.lastSyncedAt)&&(identical(other.pendingRecords, _this.pendingRecords) || other.pendingRecords == _this.pendingRecords)&&(identical(other.isUploading, _this.isUploading) || other.isUploading == _this.isUploading)&&(identical(other.ownerId, _this.ownerId) || other.ownerId == _this.ownerId)&&(identical(other.isSuspended, _this.isSuspended) || other.isSuspended == _this.isSuspended));
}


@override
int get hashCode {
  final _this = this as SyncState;
  return Object.hash(runtimeType,_this.phase,_this.hasSynced,_this.lastSyncedAt,_this.pendingRecords,_this.isUploading,_this.ownerId,_this.isSuspended);
}

@override
String toString() {
  final _this = this as SyncState;
  return 'SyncState(phase: ${_this.phase}, hasSynced: ${_this.hasSynced}, lastSyncedAt: ${_this.lastSyncedAt}, pendingRecords: ${_this.pendingRecords}, isUploading: ${_this.isUploading}, ownerId: ${_this.ownerId}, isSuspended: ${_this.isSuspended})';
}


}

/// @nodoc
abstract mixin class $SyncStateCopyWith<$Res>  {
  factory $SyncStateCopyWith(SyncState value, $Res Function(SyncState) _then) = _$SyncStateCopyWithImpl;
@useResult
$Res call({
 SyncPhase phase, bool hasSynced, DateTime? lastSyncedAt, int pendingRecords, bool isUploading, String? ownerId, bool isSuspended
});




}
/// @nodoc
class _$SyncStateCopyWithImpl<$Res>
    implements $SyncStateCopyWith<$Res> {
  _$SyncStateCopyWithImpl(this._self, this._then);

  final SyncState _self;
  final $Res Function(SyncState) _then;

/// Create a copy of SyncState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? phase = null,Object? hasSynced = null,Object? lastSyncedAt = freezed,Object? pendingRecords = null,Object? isUploading = null,Object? ownerId = freezed,Object? isSuspended = null,}) {
  return _then(SyncState(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as SyncPhase,hasSynced: null == hasSynced ? _self.hasSynced : hasSynced // ignore: cast_nullable_to_non_nullable
as bool,lastSyncedAt: freezed == lastSyncedAt ? _self.lastSyncedAt : lastSyncedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,pendingRecords: null == pendingRecords ? _self.pendingRecords : pendingRecords // ignore: cast_nullable_to_non_nullable
as int,isUploading: null == isUploading ? _self.isUploading : isUploading // ignore: cast_nullable_to_non_nullable
as bool,ownerId: freezed == ownerId ? _self.ownerId : ownerId // ignore: cast_nullable_to_non_nullable
as String?,isSuspended: null == isSuspended ? _self.isSuspended : isSuspended // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [SyncState].
extension SyncStatePatterns on SyncState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SyncState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SyncState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SyncState value)  $default,){
final _that = this;
switch (_that) {
case _SyncState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SyncState value)?  $default,){
final _that = this;
switch (_that) {
case _SyncState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( SyncPhase phase,  bool hasSynced,  DateTime? lastSyncedAt,  int pendingRecords,  bool isUploading,  String? ownerId,  bool isSuspended)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SyncState() when $default != null:
return $default(_that.phase,_that.hasSynced,_that.lastSyncedAt,_that.pendingRecords,_that.isUploading,_that.ownerId,_that.isSuspended);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( SyncPhase phase,  bool hasSynced,  DateTime? lastSyncedAt,  int pendingRecords,  bool isUploading,  String? ownerId,  bool isSuspended)  $default,) {final _that = this;
switch (_that) {
case _SyncState():
return $default(_that.phase,_that.hasSynced,_that.lastSyncedAt,_that.pendingRecords,_that.isUploading,_that.ownerId,_that.isSuspended);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( SyncPhase phase,  bool hasSynced,  DateTime? lastSyncedAt,  int pendingRecords,  bool isUploading,  String? ownerId,  bool isSuspended)?  $default,) {final _that = this;
switch (_that) {
case _SyncState() when $default != null:
return $default(_that.phase,_that.hasSynced,_that.lastSyncedAt,_that.pendingRecords,_that.isUploading,_that.ownerId,_that.isSuspended);case _:
  return null;

}
}

}

/// @nodoc


class _SyncState implements SyncState {
  const _SyncState({required this.phase, required this.hasSynced, required this.lastSyncedAt, required this.pendingRecords, required this.isUploading, required this.ownerId, required this.isSuspended});
  

@override final  SyncPhase phase;
/// 한 번이라도 끝까지 받았는지. false 이면 "없음" 이라고 단정할 수 없다.
@override final  bool hasSynced;
@override final  DateTime? lastSyncedAt;
/// 아직 보내지 못한 항목 수. 같은 항목을 여러 번 고쳐도 1이다.
@override final  int pendingRecords;
@override final  bool isUploading;
/// 기기에 있는 동기화 데이터의 주인. 데이터가 없으면 null.
@override final  String? ownerId;
/// 세션이 끊겨, 보내지 못한 변경을 숨긴 채 보관하고 있는지.
@override final  bool isSuspended;

/// Create a copy of SyncState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SyncStateCopyWith<_SyncState> get copyWith => __$SyncStateCopyWithImpl<_SyncState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SyncState&&(identical(other.phase, phase) || other.phase == phase)&&(identical(other.hasSynced, hasSynced) || other.hasSynced == hasSynced)&&(identical(other.lastSyncedAt, lastSyncedAt) || other.lastSyncedAt == lastSyncedAt)&&(identical(other.pendingRecords, pendingRecords) || other.pendingRecords == pendingRecords)&&(identical(other.isUploading, isUploading) || other.isUploading == isUploading)&&(identical(other.ownerId, ownerId) || other.ownerId == ownerId)&&(identical(other.isSuspended, isSuspended) || other.isSuspended == isSuspended));
}


@override
int get hashCode {
    return Object.hash(runtimeType,phase,hasSynced,lastSyncedAt,pendingRecords,isUploading,ownerId,isSuspended);
}

@override
String toString() {
    return 'SyncState(phase: $phase, hasSynced: $hasSynced, lastSyncedAt: $lastSyncedAt, pendingRecords: $pendingRecords, isUploading: $isUploading, ownerId: $ownerId, isSuspended: $isSuspended)';
}


}

/// @nodoc
abstract mixin class _$SyncStateCopyWith<$Res> implements $SyncStateCopyWith<$Res> {
  factory _$SyncStateCopyWith(_SyncState value, $Res Function(_SyncState) _then) = __$SyncStateCopyWithImpl;
@override @useResult
$Res call({
 SyncPhase phase, bool hasSynced, DateTime? lastSyncedAt, int pendingRecords, bool isUploading, String? ownerId, bool isSuspended
});




}
/// @nodoc
class __$SyncStateCopyWithImpl<$Res>
    implements _$SyncStateCopyWith<$Res> {
  __$SyncStateCopyWithImpl(this._self, this._then);

  final _SyncState _self;
  final $Res Function(_SyncState) _then;

/// Create a copy of SyncState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? phase = null,Object? hasSynced = null,Object? lastSyncedAt = freezed,Object? pendingRecords = null,Object? isUploading = null,Object? ownerId = freezed,Object? isSuspended = null,}) {
  return _then(_SyncState(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as SyncPhase,hasSynced: null == hasSynced ? _self.hasSynced : hasSynced // ignore: cast_nullable_to_non_nullable
as bool,lastSyncedAt: freezed == lastSyncedAt ? _self.lastSyncedAt : lastSyncedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,pendingRecords: null == pendingRecords ? _self.pendingRecords : pendingRecords // ignore: cast_nullable_to_non_nullable
as int,isUploading: null == isUploading ? _self.isUploading : isUploading // ignore: cast_nullable_to_non_nullable
as bool,ownerId: freezed == ownerId ? _self.ownerId : ownerId // ignore: cast_nullable_to_non_nullable
as String?,isSuspended: null == isSuspended ? _self.isSuspended : isSuspended // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$SyncRejection {

 String get table; String get recordId; MutationKind get kind; String get reason;/// 거부될 때 이 기기에 있던 행.
 Map<String, Object?> get data;
/// Create a copy of SyncRejection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SyncRejectionCopyWith<SyncRejection> get copyWith => _$SyncRejectionCopyWithImpl<SyncRejection>(this as SyncRejection, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SyncRejection;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SyncRejection&&(identical(other.table, _this.table) || other.table == _this.table)&&(identical(other.recordId, _this.recordId) || other.recordId == _this.recordId)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&const DeepCollectionEquality().equals(other.data, _this.data));
}


@override
int get hashCode {
  final _this = this as SyncRejection;
  return Object.hash(runtimeType,_this.table,_this.recordId,_this.kind,_this.reason,const DeepCollectionEquality().hash(_this.data));
}

@override
String toString() {
  final _this = this as SyncRejection;
  return 'SyncRejection(table: ${_this.table}, recordId: ${_this.recordId}, kind: ${_this.kind}, reason: ${_this.reason}, data: ${_this.data})';
}


}

/// @nodoc
abstract mixin class $SyncRejectionCopyWith<$Res>  {
  factory $SyncRejectionCopyWith(SyncRejection value, $Res Function(SyncRejection) _then) = _$SyncRejectionCopyWithImpl;
@useResult
$Res call({
 String table, String recordId, MutationKind kind, String reason, Map<String, Object?> data
});




}
/// @nodoc
class _$SyncRejectionCopyWithImpl<$Res>
    implements $SyncRejectionCopyWith<$Res> {
  _$SyncRejectionCopyWithImpl(this._self, this._then);

  final SyncRejection _self;
  final $Res Function(SyncRejection) _then;

/// Create a copy of SyncRejection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? table = null,Object? recordId = null,Object? kind = null,Object? reason = null,Object? data = null,}) {
  return _then(SyncRejection(
table: null == table ? _self.table : table // ignore: cast_nullable_to_non_nullable
as String,recordId: null == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as MutationKind,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [SyncRejection].
extension SyncRejectionPatterns on SyncRejection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SyncRejection value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SyncRejection() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SyncRejection value)  $default,){
final _that = this;
switch (_that) {
case _SyncRejection():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SyncRejection value)?  $default,){
final _that = this;
switch (_that) {
case _SyncRejection() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String table,  String recordId,  MutationKind kind,  String reason,  Map<String, Object?> data)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SyncRejection() when $default != null:
return $default(_that.table,_that.recordId,_that.kind,_that.reason,_that.data);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String table,  String recordId,  MutationKind kind,  String reason,  Map<String, Object?> data)  $default,) {final _that = this;
switch (_that) {
case _SyncRejection():
return $default(_that.table,_that.recordId,_that.kind,_that.reason,_that.data);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String table,  String recordId,  MutationKind kind,  String reason,  Map<String, Object?> data)?  $default,) {final _that = this;
switch (_that) {
case _SyncRejection() when $default != null:
return $default(_that.table,_that.recordId,_that.kind,_that.reason,_that.data);case _:
  return null;

}
}

}

/// @nodoc


class _SyncRejection implements SyncRejection {
  const _SyncRejection({required this.table, required this.recordId, required this.kind, required this.reason, required  Map<String, Object?> data}): _data = data;
  

@override final  String table;
@override final  String recordId;
@override final  MutationKind kind;
@override final  String reason;
/// 거부될 때 이 기기에 있던 행.
 final  Map<String, Object?> _data;
/// 거부될 때 이 기기에 있던 행.
@override Map<String, Object?> get data {
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_data);
}


/// Create a copy of SyncRejection
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SyncRejectionCopyWith<_SyncRejection> get copyWith => __$SyncRejectionCopyWithImpl<_SyncRejection>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SyncRejection&&(identical(other.table, table) || other.table == table)&&(identical(other.recordId, recordId) || other.recordId == recordId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.reason, reason) || other.reason == reason)&&const DeepCollectionEquality().equals(other.data, _data));
}


@override
int get hashCode {
    return Object.hash(runtimeType,table,recordId,kind,reason,const DeepCollectionEquality().hash(_data));
}

@override
String toString() {
    return 'SyncRejection(table: $table, recordId: $recordId, kind: $kind, reason: $reason, data: $data)';
}


}

/// @nodoc
abstract mixin class _$SyncRejectionCopyWith<$Res> implements $SyncRejectionCopyWith<$Res> {
  factory _$SyncRejectionCopyWith(_SyncRejection value, $Res Function(_SyncRejection) _then) = __$SyncRejectionCopyWithImpl;
@override @useResult
$Res call({
 String table, String recordId, MutationKind kind, String reason, Map<String, Object?> data
});




}
/// @nodoc
class __$SyncRejectionCopyWithImpl<$Res>
    implements _$SyncRejectionCopyWith<$Res> {
  __$SyncRejectionCopyWithImpl(this._self, this._then);

  final _SyncRejection _self;
  final $Res Function(_SyncRejection) _then;

/// Create a copy of SyncRejection
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? table = null,Object? recordId = null,Object? kind = null,Object? reason = null,Object? data = null,}) {
  return _then(_SyncRejection(
table: null == table ? _self.table : table // ignore: cast_nullable_to_non_nullable
as String,recordId: null == recordId ? _self.recordId : recordId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as MutationKind,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

// dart format on
