extends TestCase
## Zeile der Auftragskarte für Aufträge über mehrere Paletten.


class Part extends Order:
	var flaws := {}


class Work extends RefCounted:
	var size := 4
	var staged: Array[Order] = []
	var closing := 0.0

	func amount() -> int:
		return staged.size() * 120


func _part(flaws := {}) -> Part:
	var result := Part.new()
	result.flaws = flaws
	return result


func test_job_row_shows_each_pallet() -> void:
	var job := Work.new()
	var open := _part()
	job.staged = [_part(), _part({"missing": 2})] as Array[Order]
	check(JobRow.marks_of(job, open) == [JobRow.Mark.DONE, JobRow.Mark.FLAWED, JobRow.Mark.NOW, JobRow.Mark.OPEN], "Zeichen: %s" % [JobRow.marks_of(job, open)])
	job.staged = [_part(), _part(), _part(), open] as Array[Order]
	check(JobRow.marks_of(job, open).count(JobRow.Mark.DONE) == 4, "Fertiger Auftrag zeigt noch offene Paletten")
	var row := JobRow.new()
	add_child(row)
	job.closing = 42.0
	for slim in [false, true]:
		row.show_job(job, open, slim)
		await get_tree().process_frame
		check(row._clock.visible and "42" in row._clock.text, "Keine Zeit zum Nachbessern zu sehen")
		check(row.get_combined_minimum_size().x < OrderCards.WIDTH - 28.0, "Zeile zu breit")
	job.size = 6
	job.closing = 0.0
	row.show_job(job, _part(), false)
	check(row.marks.size() == 6 and not row._clock.visible, "Sechs Paletten: %d Zeichen" % row.marks.size())
	row.queue_free()
