import java.nio.file.Files;
import java.nio.file.Path;
import org.squiddev.cobalt.LuaState;
import org.squiddev.cobalt.LuaThread;
import org.squiddev.cobalt.LuaTable;
import org.squiddev.cobalt.ValueFactory;
import org.squiddev.cobalt.compiler.LoadState;
import org.squiddev.cobalt.lib.Bit32Lib;
import org.squiddev.cobalt.lib.CoreLibraries;

/** Use CC's interpreter and ROM serializers, with synthetic host devices only. */
class CobaltCheck {
    public static void main(String[] args) throws Exception {
        for (String test : args) {
            var state = LuaState.builder().build();
            CoreLibraries.debugGlobals(state);
            Bit32Lib.add(state);
            var files = new LuaTable();
            for (String folder : new String[]{"tests", "src", "dist", "rootfs", "repository", "examples", "sdk"}) {
                try (var paths = Files.walk(Path.of(folder))) {
                    for (Path path : paths.filter(Files::isRegularFile).toList()) {
                        files.rawset(path.toString(), ValueFactory.valueOf(Files.readAllBytes(path)));
                    }
                }
            }
            for (String name : new String[]{"manifest.json", "VERSION", "install.lua", "startup.lua", "uninstall.lua"}) {
                files.rawset(name, ValueFactory.valueOf(Files.readAllBytes(Path.of(name))));
            }
            state.globals().rawset("files", files);
            state.globals().rawset("test", ValueFactory.valueOf(test));
            try (var input = Files.newInputStream(Path.of("tests/cobalt.lua"))) {
                var entry = LoadState.load(state, input, "@tests/cobalt.lua", state.globals());
                var result = LuaThread.runMain(state, entry);
                if (result == null || !result.first().toBoolean()) throw new AssertionError("Unexpected yield");
            }
            System.out.println("PASS Cobalt: " + test);
        }
    }
}
