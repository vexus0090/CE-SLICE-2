package funkin.backend.vslice.api;

/** `funkin.play.song.Song` de V-Slice: los `.hxc` de cancion extienden esto (`super("id")`). Solo corre en esa cancion. */
class Song extends Module {
	public function new(id:String) {
		super(id, 1000);
		this.songId = id;
	}
}
