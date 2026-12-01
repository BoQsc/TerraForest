# SPDX-License-Identifier: 0BSD
extends Node
var model_tool:Dictionary={"catalog":[]}
var asset:Resource
func authoring_sources()->Array[Dictionary]:
	return [{"id":"fixture.composite","package":"test.fixture","asset":asset,"kind":"prefab"}]
