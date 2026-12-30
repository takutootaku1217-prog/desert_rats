shader_type canvas_item;
render_mode unshaded;
#include "res://fx/Distance.gdshaderinc"
void fragment(){
    COLOR=distance_ink(COLOR);
}
