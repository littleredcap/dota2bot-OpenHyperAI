// Offline replay evidence only. Never loaded by the Dota client or Bot.
import java.io.*;
import java.nio.file.*;
import java.util.*;
import skadistats.clarity.model.*;
import skadistats.clarity.processor.entities.*;
import skadistats.clarity.processor.gameevents.*;
import skadistats.clarity.processor.reader.*;
import skadistats.clarity.processor.runner.*;
import skadistats.clarity.processor.stringtables.*;
import skadistats.clarity.source.MappedFileSource;
import skadistats.clarity.wire.dota.common.proto.DOTAUserMessages.*;

@UsesEntities
@UsesStringTable("EntityNames")
public class ReplayProjectileWindow implements AutoCloseable {
    static final class WindowEnd extends RuntimeException {}
    final Path out; final PrintWriter rows; final double begin,end;
    int horn=-1,horns=0,count=0,last=-1; boolean completed=false;
    ReplayProjectileWindow(String[] args)throws Exception {
        out=Path.of(args[1]);begin=Double.parseDouble(args[2]);end=Double.parseDouble(args[3]);
        if(Files.exists(out))throw new IOException("Preserve evidence: "+out);
        Files.createDirectories(out);rows=new PrintWriter(Files.newBufferedWriter(out.resolve("projectiles.tsv")));
        rows.println("tick\tseconds\ttype\tsource_raw\ttarget_raw\tsource\ttarget\tmessage");
    }
    static String text(Object x){return x==null?"":x.toString().replace('\t',' ').replace('\n',' ').replace('\r',' ');}
    static Object prop(Entity e,String key){var fp=e.getFieldPathForName(key);return fp==null?null:e.getPropertyForFieldPath(fp);}
    static Number num(Entity e,String key){Object value=prop(e,key);return value instanceof Number n?n:null;}
    static String coord(Entity e,String axis){
        Number cell=num(e,"CBodyComponent.m_cell"+axis),offset=num(e,"CBodyComponent.m_vec"+axis);
        return cell==null||offset==null?"?":Double.toString((cell.doubleValue()-128)*128+offset.doubleValue());
    }
    String entity(Context ctx,int raw){
        var entities=ctx.getProcessor(Entities.class);Entity e=entities.getByHandle(raw);
        if(e==null&&raw>=0&&raw<16384)e=entities.getByIndex(raw);
        if(e==null)return "unresolved";
        StringTable names=ctx.getProcessor(StringTables.class).forName("EntityNames");
        Number index=num(e,"m_pEntity.m_nameStringTableIndex");
        String name=index!=null&&names!=null&&names.hasIndex(index.intValue())?names.getNameByIndex(index.intValue()):"";
        return text(e.getDtClass().getDtName())+";handle="+e.getHandle()+";index="+e.getIndex()+";name="+text(name)
            +";team="+num(e,"m_iTeamNum")+";hp="+num(e,"m_iHealth")+";x="+coord(e,"X")+";y="+coord(e,"Y");
    }
    void emit(Context ctx,String type,int source,int target,Object message){
        if(horn<0)return;int tick=ctx.getTick();double at=(tick-horn)/30.0;
        if(at<begin||at>end)return;
        rows.printf(Locale.ROOT,"%d\t%.5f\t%s\t%d\t%d\t%s\t%s\t%s%n",tick,at,type,source,target,
            entity(ctx,source),entity(ctx,target),text(message));count++;
    }
    @OnCombatLogEntry public void event(Context ctx,CombatLogEntry e){
        if(e.getType().name().equals("DOTA_COMBATLOG_GAME_STATE")&&e.hasValue()&&e.getValue()==5){horn=ctx.getTick();horns++;}
    }
    @OnMessage(CDOTAUserMsg_TE_Projectile.class)
    public void projectile(Context ctx,CDOTAUserMsg_TE_Projectile msg){emit(ctx,"projectile",msg.getSource(),msg.getTarget(),msg);}
    @OnMessage(CDOTAUserMsg_TE_ProjectileLoc.class)
    public void projectileLoc(Context ctx,CDOTAUserMsg_TE_ProjectileLoc msg){emit(ctx,"projectile_loc",-1,-1,msg);}
    @OnMessage(CDOTAUserMsg_TE_DestroyProjectile.class)
    public void destroy(Context ctx,CDOTAUserMsg_TE_DestroyProjectile msg){emit(ctx,"destroy",-1,-1,msg);}
    @OnTickEnd public void tick(Context ctx,boolean synthetic){
        last=ctx.getTick();if(horn>=0&&(last-horn)/30.0>end){completed=true;throw new WindowEnd();}
    }
    public void close(){rows.flush();boolean bad=rows.checkError();rows.close();if(bad)throw new IllegalStateException("write failed");}
    public static void main(String[] args)throws Exception {
        var export=new ReplayProjectileWindow(args);
        try(var source=new MappedFileSource(args[0]);export){
            try{new SimpleRunner(source).runWith(export);}
            catch(RuntimeException e){Throwable cause=e;while(cause.getCause()!=null&&!(cause instanceof WindowEnd))cause=cause.getCause();if(!(cause instanceof WindowEnd))throw e;}
        }
        if(!export.completed||export.horns!=1)throw new IllegalStateException("incomplete window");
        String meta="{\"hornTick\":"+export.horn+",\"lastTick\":"+export.last+",\"messages\":"+export.count
            +",\"begin\":"+export.begin+",\"end\":"+export.end+",\"completeWindow\":true,\"noBotBuild\":true}";
        Files.writeString(export.out.resolve("window-complete.json"),meta);System.out.println(meta);
    }
}
