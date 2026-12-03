// Offline forensic helper only; never loaded by the Bot or client.
import java.io.*;
import java.nio.file.*;
import java.util.*;
import skadistats.clarity.model.*;
import skadistats.clarity.processor.entities.*;
import skadistats.clarity.processor.gameevents.*;
import skadistats.clarity.processor.reader.OnTickEnd;
import skadistats.clarity.processor.runner.*;
import skadistats.clarity.source.MappedFileSource;

@UsesEntities
public class ReplayVisibility implements AutoCloseable {
    final Path output; final PrintWriter rows; final double begin,end;
    int horn=-1,horns=0,last=-1,count=0;
    ReplayVisibility(Path path,double a,double b)throws Exception {
        if(Files.exists(path))throw new IOException("Preserve existing evidence: "+path);
        output=path;begin=a;end=b;Files.createDirectories(path);
        rows=new PrintWriter(Files.newBufferedWriter(path.resolve("visibility.tsv")));
        rows.println("tick\tseconds\thandle\tindex\tteam\tclass\thp\tx\ty\trad_visible\tdire_visible\trad_mask\tdire_mask");
    }
    static Object prop(Entity e,String key){var fp=e.getFieldPathForName(key);return fp==null?null:e.getPropertyForFieldPath(fp);}
    static Number num(Entity e,String key){Object v=prop(e,key);return v instanceof Number n?n:null;}
    static String coordinate(Entity e,String axis){
        Number cell=num(e,"CBodyComponent.m_cell"+axis),offset=num(e,"CBodyComponent.m_vec"+axis);
        return cell==null||offset==null?"":Double.toString((cell.doubleValue()-128)*128+offset.doubleValue());
    }
    @OnCombatLogEntry public void event(Context ctx,CombatLogEntry e){
        if(e.getType().name().equals("DOTA_COMBATLOG_GAME_STATE")&&e.hasValue()&&e.getValue()==5){horn=ctx.getTick();horns++;}
    }
    @OnTickEnd public void tick(Context ctx,boolean synthetic){
        int tick=ctx.getTick();last=Math.max(last,tick);
        if(synthetic||horn<0||tick%3!=0)return;
        double seconds=(tick-horn)/30.0;if(seconds<begin||seconds>end)return;
        var entities=ctx.getProcessor(Entities.class);
        var active=entities.stream().filter(Entity::isActive).toList();
        Entity radiant=null,dire=null;
        for(Entity e:active){String cls=e.getDtClass().getDtName();if(cls.equals("CDOTA_DataRadiant"))radiant=e;else if(cls.equals("CDOTA_DataDire"))dire=e;}
        for(Entity e:active){
            String cls=e.getDtClass().getDtName();if(!cls.startsWith("CDOTA_Unit_Hero_"))continue;
            int index=e.getIndex();if(index<0||index>=16384)throw new IllegalStateException("Unexpected NPC index "+index);
            String key=String.format("m_bNPCVisibleState.%04d",index/64);
            Number rad=radiant==null?null:num(radiant,key),di=dire==null?null:num(dire,key);
            String rv=rad==null?"unknown":Boolean.toString(((rad.longValue()>>>(index%64))&1L)!=0);
            String dv=di==null?"unknown":Boolean.toString(((di.longValue()>>>(index%64))&1L)!=0);
            rows.printf(Locale.ROOT,"%d\t%.5f\t%d\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s%n",tick,seconds,
                e.getHandle(),index,num(e,"m_iTeamNum"),cls,num(e,"m_iHealth"),coordinate(e,"X"),coordinate(e,"Y"),rv,dv,
                rad==null?"missing":Long.toUnsignedString(rad.longValue()),di==null?"missing":Long.toUnsignedString(di.longValue()));count++;
        }
    }
    public void close(){rows.flush();boolean bad=rows.checkError();rows.close();if(bad)throw new IllegalStateException("Visibility export failed");}
    public static void main(String[] args)throws Exception{
        if(args.length!=4)throw new IllegalArgumentException("REPLAY OUTPUT BEGIN_SECONDS END_SECONDS");
        var export=new ReplayVisibility(Path.of(args[1]),Double.parseDouble(args[2]),Double.parseDouble(args[3]));
        try(var source=new MappedFileSource(args[0]);export){new SimpleRunner(source).runWith(export);}
        if(export.horns!=1||export.count==0)throw new IllegalStateException("Missing actual horn or visibility frames");
        String meta="{\"hornTick\":"+export.horn+",\"lastTick\":"+export.last+",\"rows\":"+export.count+",\"strideTicks\":3,\"complete\":true}";
        Files.writeString(export.output.resolve("complete.json"),meta);System.out.println(meta);
    }
}
