// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'list_directory.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ShoppingListRef {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ShoppingListRef);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ShoppingListRef()';
}


}

/// @nodoc
class $ShoppingListRefCopyWith<$Res>  {
$ShoppingListRefCopyWith(ShoppingListRef _, $Res Function(ShoppingListRef) __);
}


/// Adds pattern-matching-related methods to [ShoppingListRef].
extension ShoppingListRefPatterns on ShoppingListRef {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( DeviceList value)?  device,TResult Function( GroupList value)?  group,required TResult orElse(),}){
final _that = this;
switch (_that) {
case DeviceList() when device != null:
return device(_that);case GroupList() when group != null:
return group(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( DeviceList value)  device,required TResult Function( GroupList value)  group,}){
final _that = this;
switch (_that) {
case DeviceList():
return device(_that);case GroupList():
return group(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( DeviceList value)?  device,TResult? Function( GroupList value)?  group,}){
final _that = this;
switch (_that) {
case DeviceList() when device != null:
return device(_that);case GroupList() when group != null:
return group(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  device,TResult Function( String groupId)?  group,required TResult orElse(),}) {final _that = this;
switch (_that) {
case DeviceList() when device != null:
return device();case GroupList() when group != null:
return group(_that.groupId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  device,required TResult Function( String groupId)  group,}) {final _that = this;
switch (_that) {
case DeviceList():
return device();case GroupList():
return group(_that.groupId);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  device,TResult? Function( String groupId)?  group,}) {final _that = this;
switch (_that) {
case DeviceList() when device != null:
return device();case GroupList() when group != null:
return group(_that.groupId);case _:
  return null;

}
}

}

/// @nodoc


class DeviceList implements ShoppingListRef {
  const DeviceList();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is DeviceList);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ShoppingListRef.device()';
}


}




/// @nodoc


class GroupList implements ShoppingListRef {
  const GroupList(this.groupId);
  

 final  String groupId;

/// Create a copy of ShoppingListRef
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GroupListCopyWith<GroupList> get copyWith => _$GroupListCopyWithImpl<GroupList>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GroupList&&(identical(other.groupId, groupId) || other.groupId == groupId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,groupId);
}

@override
String toString() {
    return 'ShoppingListRef.group(groupId: $groupId)';
}


}

/// @nodoc
abstract mixin class $GroupListCopyWith<$Res> implements $ShoppingListRefCopyWith<$Res> {
  factory $GroupListCopyWith(GroupList value, $Res Function(GroupList) _then) = _$GroupListCopyWithImpl;
@useResult
$Res call({
 String groupId
});




}
/// @nodoc
class _$GroupListCopyWithImpl<$Res>
    implements $GroupListCopyWith<$Res> {
  _$GroupListCopyWithImpl(this._self, this._then);

  final GroupList _self;
  final $Res Function(GroupList) _then;

/// Create a copy of ShoppingListRef
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? groupId = null,}) {
  return _then(GroupList(
null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$ListMember {

 String get userId; String get displayName;
/// Create a copy of ListMember
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ListMemberCopyWith<ListMember> get copyWith => _$ListMemberCopyWithImpl<ListMember>(this as ListMember, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ListMember;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ListMember&&(identical(other.userId, _this.userId) || other.userId == _this.userId)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName));
}


@override
int get hashCode {
  final _this = this as ListMember;
  return Object.hash(runtimeType,_this.userId,_this.displayName);
}

@override
String toString() {
  final _this = this as ListMember;
  return 'ListMember(userId: ${_this.userId}, displayName: ${_this.displayName})';
}


}

/// @nodoc
abstract mixin class $ListMemberCopyWith<$Res>  {
  factory $ListMemberCopyWith(ListMember value, $Res Function(ListMember) _then) = _$ListMemberCopyWithImpl;
@useResult
$Res call({
 String userId, String displayName
});




}
/// @nodoc
class _$ListMemberCopyWithImpl<$Res>
    implements $ListMemberCopyWith<$Res> {
  _$ListMemberCopyWithImpl(this._self, this._then);

  final ListMember _self;
  final $Res Function(ListMember) _then;

/// Create a copy of ListMember
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? displayName = null,}) {
  return _then(ListMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ListMember].
extension ListMemberPatterns on ListMember {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ListMember value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ListMember() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ListMember value)  $default,){
final _that = this;
switch (_that) {
case _ListMember():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ListMember value)?  $default,){
final _that = this;
switch (_that) {
case _ListMember() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String userId,  String displayName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ListMember() when $default != null:
return $default(_that.userId,_that.displayName);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String userId,  String displayName)  $default,) {final _that = this;
switch (_that) {
case _ListMember():
return $default(_that.userId,_that.displayName);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String userId,  String displayName)?  $default,) {final _that = this;
switch (_that) {
case _ListMember() when $default != null:
return $default(_that.userId,_that.displayName);case _:
  return null;

}
}

}

/// @nodoc


class _ListMember implements ListMember {
  const _ListMember({required this.userId, required this.displayName});
  

@override final  String userId;
@override final  String displayName;

/// Create a copy of ListMember
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ListMemberCopyWith<_ListMember> get copyWith => __$ListMemberCopyWithImpl<_ListMember>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ListMember&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.displayName, displayName) || other.displayName == displayName));
}


@override
int get hashCode {
    return Object.hash(runtimeType,userId,displayName);
}

@override
String toString() {
    return 'ListMember(userId: $userId, displayName: $displayName)';
}


}

/// @nodoc
abstract mixin class _$ListMemberCopyWith<$Res> implements $ListMemberCopyWith<$Res> {
  factory _$ListMemberCopyWith(_ListMember value, $Res Function(_ListMember) _then) = __$ListMemberCopyWithImpl;
@override @useResult
$Res call({
 String userId, String displayName
});




}
/// @nodoc
class __$ListMemberCopyWithImpl<$Res>
    implements _$ListMemberCopyWith<$Res> {
  __$ListMemberCopyWithImpl(this._self, this._then);

  final _ListMember _self;
  final $Res Function(_ListMember) _then;

/// Create a copy of ListMember
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? displayName = null,}) {
  return _then(_ListMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$GroupListOption {

 String get groupId; String get name;/// 이름순.
 List<ListMember> get members;
/// Create a copy of GroupListOption
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GroupListOptionCopyWith<GroupListOption> get copyWith => _$GroupListOptionCopyWithImpl<GroupListOption>(this as GroupListOption, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as GroupListOption;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GroupListOption&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.name, _this.name) || other.name == _this.name)&&const DeepCollectionEquality().equals(other.members, _this.members));
}


@override
int get hashCode {
  final _this = this as GroupListOption;
  return Object.hash(runtimeType,_this.groupId,_this.name,const DeepCollectionEquality().hash(_this.members));
}

@override
String toString() {
  final _this = this as GroupListOption;
  return 'GroupListOption(groupId: ${_this.groupId}, name: ${_this.name}, members: ${_this.members})';
}


}

/// @nodoc
abstract mixin class $GroupListOptionCopyWith<$Res>  {
  factory $GroupListOptionCopyWith(GroupListOption value, $Res Function(GroupListOption) _then) = _$GroupListOptionCopyWithImpl;
@useResult
$Res call({
 String groupId, String name, List<ListMember> members
});




}
/// @nodoc
class _$GroupListOptionCopyWithImpl<$Res>
    implements $GroupListOptionCopyWith<$Res> {
  _$GroupListOptionCopyWithImpl(this._self, this._then);

  final GroupListOption _self;
  final $Res Function(GroupListOption) _then;

/// Create a copy of GroupListOption
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? groupId = null,Object? name = null,Object? members = null,}) {
  return _then(GroupListOption(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as List<ListMember>,
  ));
}

}


/// Adds pattern-matching-related methods to [GroupListOption].
extension GroupListOptionPatterns on GroupListOption {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GroupListOption value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GroupListOption() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GroupListOption value)  $default,){
final _that = this;
switch (_that) {
case _GroupListOption():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GroupListOption value)?  $default,){
final _that = this;
switch (_that) {
case _GroupListOption() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String groupId,  String name,  List<ListMember> members)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GroupListOption() when $default != null:
return $default(_that.groupId,_that.name,_that.members);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String groupId,  String name,  List<ListMember> members)  $default,) {final _that = this;
switch (_that) {
case _GroupListOption():
return $default(_that.groupId,_that.name,_that.members);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String groupId,  String name,  List<ListMember> members)?  $default,) {final _that = this;
switch (_that) {
case _GroupListOption() when $default != null:
return $default(_that.groupId,_that.name,_that.members);case _:
  return null;

}
}

}

/// @nodoc


class _GroupListOption extends GroupListOption {
  const _GroupListOption({required this.groupId, required this.name, required  List<ListMember> members}): _members = members,super._();
  

@override final  String groupId;
@override final  String name;
/// 이름순.
 final  List<ListMember> _members;
/// 이름순.
@override List<ListMember> get members {
  if (_members is EqualUnmodifiableListView) return _members;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_members);
}


/// Create a copy of GroupListOption
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GroupListOptionCopyWith<_GroupListOption> get copyWith => __$GroupListOptionCopyWithImpl<_GroupListOption>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GroupListOption&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.name, name) || other.name == name)&&const DeepCollectionEquality().equals(other.members, _members));
}


@override
int get hashCode {
    return Object.hash(runtimeType,groupId,name,const DeepCollectionEquality().hash(_members));
}

@override
String toString() {
    return 'GroupListOption(groupId: $groupId, name: $name, members: $members)';
}


}

/// @nodoc
abstract mixin class _$GroupListOptionCopyWith<$Res> implements $GroupListOptionCopyWith<$Res> {
  factory _$GroupListOptionCopyWith(_GroupListOption value, $Res Function(_GroupListOption) _then) = __$GroupListOptionCopyWithImpl;
@override @useResult
$Res call({
 String groupId, String name, List<ListMember> members
});




}
/// @nodoc
class __$GroupListOptionCopyWithImpl<$Res>
    implements _$GroupListOptionCopyWith<$Res> {
  __$GroupListOptionCopyWithImpl(this._self, this._then);

  final _GroupListOption _self;
  final $Res Function(_GroupListOption) _then;

/// Create a copy of GroupListOption
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? groupId = null,Object? name = null,Object? members = null,}) {
  return _then(_GroupListOption(
groupId: null == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,members: null == members ? _self._members : members // ignore: cast_nullable_to_non_nullable
as List<ListMember>,
  ));
}


}

/// @nodoc
mixin _$ShoppingLists {

 ShoppingListRef get current;/// 먼저 만들어진 순.
 List<GroupListOption> get groups;/// 보던 그룹이 사라져 이 휴대폰 목록으로 바꿨다. 다시 고르면 풀린다.
 bool get isLost;
/// Create a copy of ShoppingLists
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShoppingListsCopyWith<ShoppingLists> get copyWith => _$ShoppingListsCopyWithImpl<ShoppingLists>(this as ShoppingLists, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ShoppingLists;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShoppingLists&&(identical(other.current, _this.current) || other.current == _this.current)&&const DeepCollectionEquality().equals(other.groups, _this.groups)&&(identical(other.isLost, _this.isLost) || other.isLost == _this.isLost));
}


@override
int get hashCode {
  final _this = this as ShoppingLists;
  return Object.hash(runtimeType,_this.current,const DeepCollectionEquality().hash(_this.groups),_this.isLost);
}

@override
String toString() {
  final _this = this as ShoppingLists;
  return 'ShoppingLists(current: ${_this.current}, groups: ${_this.groups}, isLost: ${_this.isLost})';
}


}

/// @nodoc
abstract mixin class $ShoppingListsCopyWith<$Res>  {
  factory $ShoppingListsCopyWith(ShoppingLists value, $Res Function(ShoppingLists) _then) = _$ShoppingListsCopyWithImpl;
@useResult
$Res call({
 ShoppingListRef current, List<GroupListOption> groups, bool isLost
});


$ShoppingListRefCopyWith<$Res> get current;

}
/// @nodoc
class _$ShoppingListsCopyWithImpl<$Res>
    implements $ShoppingListsCopyWith<$Res> {
  _$ShoppingListsCopyWithImpl(this._self, this._then);

  final ShoppingLists _self;
  final $Res Function(ShoppingLists) _then;

/// Create a copy of ShoppingLists
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? current = null,Object? groups = null,Object? isLost = null,}) {
  return _then(ShoppingLists(
current: null == current ? _self.current : current // ignore: cast_nullable_to_non_nullable
as ShoppingListRef,groups: null == groups ? _self.groups : groups // ignore: cast_nullable_to_non_nullable
as List<GroupListOption>,isLost: null == isLost ? _self.isLost : isLost // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of ShoppingLists
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ShoppingListRefCopyWith<$Res> get current {
  
  return $ShoppingListRefCopyWith<$Res>(_self.current, (value) {
    return _then(_self.copyWith(current: value));
  });
}
}


/// Adds pattern-matching-related methods to [ShoppingLists].
extension ShoppingListsPatterns on ShoppingLists {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShoppingLists value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShoppingLists() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShoppingLists value)  $default,){
final _that = this;
switch (_that) {
case _ShoppingLists():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShoppingLists value)?  $default,){
final _that = this;
switch (_that) {
case _ShoppingLists() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ShoppingListRef current,  List<GroupListOption> groups,  bool isLost)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShoppingLists() when $default != null:
return $default(_that.current,_that.groups,_that.isLost);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ShoppingListRef current,  List<GroupListOption> groups,  bool isLost)  $default,) {final _that = this;
switch (_that) {
case _ShoppingLists():
return $default(_that.current,_that.groups,_that.isLost);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ShoppingListRef current,  List<GroupListOption> groups,  bool isLost)?  $default,) {final _that = this;
switch (_that) {
case _ShoppingLists() when $default != null:
return $default(_that.current,_that.groups,_that.isLost);case _:
  return null;

}
}

}

/// @nodoc


class _ShoppingLists extends ShoppingLists {
  const _ShoppingLists({required this.current,  List<GroupListOption> groups = const [], this.isLost = false}): _groups = groups,super._();
  

@override final  ShoppingListRef current;
/// 먼저 만들어진 순.
 final  List<GroupListOption> _groups;
/// 먼저 만들어진 순.
@override@JsonKey() List<GroupListOption> get groups {
  if (_groups is EqualUnmodifiableListView) return _groups;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_groups);
}

/// 보던 그룹이 사라져 이 휴대폰 목록으로 바꿨다. 다시 고르면 풀린다.
@override@JsonKey() final  bool isLost;

/// Create a copy of ShoppingLists
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShoppingListsCopyWith<_ShoppingLists> get copyWith => __$ShoppingListsCopyWithImpl<_ShoppingLists>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShoppingLists&&(identical(other.current, current) || other.current == current)&&const DeepCollectionEquality().equals(other.groups, _groups)&&(identical(other.isLost, isLost) || other.isLost == isLost));
}


@override
int get hashCode {
    return Object.hash(runtimeType,current,const DeepCollectionEquality().hash(_groups),isLost);
}

@override
String toString() {
    return 'ShoppingLists(current: $current, groups: $groups, isLost: $isLost)';
}


}

/// @nodoc
abstract mixin class _$ShoppingListsCopyWith<$Res> implements $ShoppingListsCopyWith<$Res> {
  factory _$ShoppingListsCopyWith(_ShoppingLists value, $Res Function(_ShoppingLists) _then) = __$ShoppingListsCopyWithImpl;
@override @useResult
$Res call({
 ShoppingListRef current, List<GroupListOption> groups, bool isLost
});


@override $ShoppingListRefCopyWith<$Res> get current;

}
/// @nodoc
class __$ShoppingListsCopyWithImpl<$Res>
    implements _$ShoppingListsCopyWith<$Res> {
  __$ShoppingListsCopyWithImpl(this._self, this._then);

  final _ShoppingLists _self;
  final $Res Function(_ShoppingLists) _then;

/// Create a copy of ShoppingLists
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? current = null,Object? groups = null,Object? isLost = null,}) {
  return _then(_ShoppingLists(
current: null == current ? _self.current : current // ignore: cast_nullable_to_non_nullable
as ShoppingListRef,groups: null == groups ? _self._groups : groups // ignore: cast_nullable_to_non_nullable
as List<GroupListOption>,isLost: null == isLost ? _self.isLost : isLost // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of ShoppingLists
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ShoppingListRefCopyWith<$Res> get current {
  
  return $ShoppingListRefCopyWith<$Res>(_self.current, (value) {
    return _then(_self.copyWith(current: value));
  });
}
}

// dart format on
