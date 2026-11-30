# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_actors/actor_provider.gd"
const Profile=preload("profile.gd")
func create_population()->RefCounted:return Profile.new()
