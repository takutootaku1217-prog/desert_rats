extends RefCounted
## 166 identical animation pages are shared with the harbour gallery.
## 30 turntable pages are raw WebP. 136 action pages live in one local ZIP.
const PORTRAITS="res://minamo_cast/book/"
const FILE_NAME="Minamo-Motion.zip"
const SIZE=29064754
const SHA256="cb597ba58dfd183087e3949c526b876bdb4b7a1e1bd12c38bc2824f25aa26509"
var tried:=false
var stream:ZIPReader
var entries:PackedStringArray
func release():
	if stream:stream.close()
	stream=null
	entries=PackedStringArray()
func open_library(root:String)->bool:
	release()
	tried=true
	var name=root.path_join(FILE_NAME)
	if not FileAccess.file_exists(name):return false
	var file=FileAccess.open(name,FileAccess.READ)
	if not file:return false
	var n=file.get_length()
	file.close()
	if n!=SIZE or FileAccess.get_sha256(name)!=SHA256:return false
	var zip=ZIPReader.new()
	if zip.open(name)!=OK:return false
	stream=zip
	entries=zip.get_files()
	if entries.size()!=136:
		release();return false
	return true
func fetch(key:String)->PackedByteArray:
	if not stream or not key in entries:return PackedByteArray()
	return stream.read_file(key)
func bytes_for(name:String)->PackedByteArray:
	var key="portrait/pages/"+name+".vwr"
	if FileAccess.file_exists(PORTRAITS+key):
		return FileAccess.get_file_as_bytes(PORTRAITS+key)
	if not tried:
		if not OS.has_feature("web"):
			open_library(PORTRAITS)
		tried=true
	return fetch(key)
