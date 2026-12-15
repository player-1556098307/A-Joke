## 用矢量路径绘制常用操作符号，不依赖设备的 emoji 字库。
class_name SkyGlyph
extends Control

var symbol: String
var ink: Color

static func attach(parent: Control, key: String, color: Color, side := 26.0) -> SkyGlyph:
	var mark := SkyGlyph.new()
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.symbol = key
	mark.ink = color
	mark.custom_minimum_size = Vector2.ONE * side
	mark.size = mark.custom_minimum_size
	parent.add_child(mark)
	return mark

func _line(coords: Array, weight := 1.65) -> void:
	var p := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		p.append(Vector2(coords[i], coords[i+1]))
	draw_polyline(p, ink, weight, true)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / 32)
	match symbol:
		"tower":
			_line([3,28,29,28])
			_line([8,28,10,13,7,9,7,5,11,5,11,9,14,9,14,4,18,4,18,9,21,9,21,5,25,5,25,9,22,13,24,28])
			_line([10,14,22,14])
			_line([14,27,14,22,16,20,18,22,18,27])
		"party":
			draw_circle(Vector2(12,10),5,ink,false,2,true)
			draw_arc(Vector2(22,11),4.5,-1.72,1.4,12,ink,2,true)
			_line([3,27,3,25,5,21,9,19,15,19,19,21,21,25,21,27,3,27])
			_line([23,19,26,20,29,24,29,27,25,27])
		"grail":
			_line([8,6,24,6,23,13,20,18,16,20,12,18,9,13,8,6])
			_line([8,9,4,9,5,14,10,16])
			_line([24,9,28,9,27,14,22,16])
			_line([16,20,16,25,10,28,22,28,16,25])
			SkyTheme.compass(self,Vector2(16,12),3.1,ink)
		"map":
			_line([3,9,12,4,20,9,29,4,29,23,20,28,12,23,3,28,3,9])
			_line([12,5,12,23])
			_line([20,9,20,27])
		"play":
			draw_colored_polygon(PackedVector2Array([Vector2(8,4),Vector2(27,16),Vector2(8,28)]),ink)
		"next":
			_line([10,6,20,16,10,26],2.2)
		"back":
			_line([15,6,5,16,15,26],2.3)
			_line([6,16,28,16],2.3)
		"power":
			draw_arc(Vector2(16,17),10.5,-1,PI+1,32,ink,2.2,true)
			_line([16,3,16,17],2.2)
		"menu":
			for y in [8,16,24]:
				_line([4,y,28,y],2.3)
		"settings":
			for i in 8:
				var d := Vector2.from_angle(i*PI/4)
				draw_line(Vector2(16,16) + d*10,Vector2(16,16) + d*13.5,ink,3.5,true)
			draw_circle(Vector2(16,16),9.5,ink,false,2,true)
			draw_circle(Vector2(16,16),4,ink,false,2,true)
		"log":
			_line([6,5,25,5,25,26,6,26,6,5])
			for y in [11,16,21]:
				_line([10,y,21,y])
		"duel":
			var card := PackedVector2Array([Vector2(7,5),Vector2(25,5),Vector2(25,18),Vector2(16,28),Vector2(7,18),Vector2(7,5)])
			draw_polyline(card,ink,1.7,true)
			SkyTheme.compass(self,Vector2(16,14),6.8,ink)
		_:
			SkyTheme.compass(self,Vector2(16,16),15,ink)
