"""Local media operations, with JSON timecodes in seconds."""
import json
import os
from pathlib import Path
import site
import sys
import tempfile

sys.stderr.reconfigure(encoding='utf-8')

def write_report(target, data):
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', dir=target.parent, delete=False) as stream:
        json.dump(data, stream, ensure_ascii=False, allow_nan=False, indent=2)
        temp=Path(stream.name)
    temp.replace(target)

def detect(path):
    from scenedetect import open_video, SceneManager
    from scenedetect.detectors import ContentDetector
    stream = open_video(str(path))
    manager = SceneManager()
    manager.add_detector(ContentDetector(min_scene_len=6))
    manager.detect_scenes(video=stream,show_progress=False)
    return [{'in':a.get_seconds(),'out':b.get_seconds()} for a,b in manager.get_scene_list(start_in_scene=True)]

def ocr(path):
    from rapidocr_onnxruntime import RapidOCR
    reader = RapidOCR(intra_op_num_threads=2, inter_op_num_threads=1)
    results,_=reader(path.read_bytes())
    return [{'text':text,'confidence':float(score),'box':box} for box,text,score in (results or [])]

def analyze(path):
    import numpy as np
    import librosa
    data,rate=librosa.load(str(path),sr=22050,mono=True)
    if len(data)==0:
        raise ValueError('未找到可分析的声音')
    hop=512
    rms=librosa.feature.rms(y=data,hop_length=hop)[0]
    tempo,beats=librosa.beat.beat_track(y=data,sr=rate,hop_length=hop)
    # Aggregate energy in 100ms windows to keep long recording reports manageable.
    step=max(1,round(.1*rate/hop))
    energy=[{'time':round(i*hop/rate,4),'rms':float(rms[i:i+step].mean())} for i in range(0,len(rms),step)]
    return {'duration':len(data)/rate,'bpm':float(np.asarray(tempo).reshape(-1)[0]),
            'beatSeconds':librosa.frames_to_time(beats,sr=rate,hop_length=hop).tolist(),'energy':energy}

def transcribe(path, model):
    from faster_whisper import WhisperModel
    engine=WhisperModel(str(model),device='cpu',compute_type='int8',cpu_threads=2,num_workers=1,local_files_only=True)
    segments,info=engine.transcribe(str(path),language='zh',beam_size=3,vad_filter=True)
    return {'duration':info.duration,'language':info.language,
            'segments':[{'in':seg.start,'out':seg.end,'text':seg.text.strip()} for seg in segments]}

def probe(pack, location):
    import numpy as np
    with tempfile.TemporaryDirectory(prefix='lingda-media-smoke-') as temp:
        path=Path(temp)
        if pack=='speech':
            wav=path/'silence.wav'
            # Generate using stdlib in the speech-only installation.
            import wave
            with wave.open(str(wav),'wb') as stream:
                stream.setparams((1,2,16000,0,'NONE','not compressed'))
                stream.writeframes(bytes(32000))
            result=transcribe(wav,location/'model')
            if result['duration']<=0: raise RuntimeError('语音组件自检失败')
            return
        import soundfile as sf
        import cv2
        video=path/'cuts.avi'
        writer=cv2.VideoWriter(str(video),cv2.VideoWriter_fourcc(*'MJPG'),12,(160,96))
        if not writer.isOpened(): raise RuntimeError('视频解码组件缺失')
        for color in (0,255):
            for _ in range(12): writer.write(np.full((96,160,3),color,dtype='uint8'))
        writer.release()
        if len(detect(video))!=2: raise RuntimeError('拆镜自检失败')
        frame=np.full((120,480,3),255,dtype='uint8')
        cv2.putText(frame,'PRICE 99',(15,85),cv2.FONT_HERSHEY_SIMPLEX,2.5,(0,0,0),4)
        image=path/'ocr.png'
        success,buf=cv2.imencode('.png',frame)
        if not success: raise RuntimeError('无法读取图片')
        image.write_bytes(buf.tobytes())
        if not any('99' in row['text'] for row in ocr(image)): raise RuntimeError('OCR 实际识别失败')
        wav=path/'pulse.wav'
        t=np.arange(22050*3)/22050
        sf.write(str(wav),.3*np.sin(2*np.pi*440*t)*((t%0.5)<.09),22050)
        if not analyze(wav)['energy']: raise RuntimeError('音频分析自检失败')

def main():
    root=Path(sys.argv[1]);action=sys.argv[2]
    probing=action.startswith('probe-')
    if probing:
        pack=action[6:];location=Path(sys.argv[3])
    else:
        pack='speech' if action=='transcribe' else 'analysis'
        marker=root/'ready'/(pack+'.json')
        if not marker.exists(): raise RuntimeError('请先在工具下载中心安装该组件')
        location=root/'packages'/Path(json.loads(marker.read_text(encoding='utf-8'))['directory']).name
    # Embedded Python disables ambient site-packages and environment variables.
    site.addsitedir(str(location))
    os.environ['NUMBA_CACHE_DIR']=str(root/'analysis-jit-cache')
    os.environ['HF_HUB_OFFLINE']='1'
    os.environ['TRANSFORMERS_OFFLINE']='1'
    if probing:
        probe(pack,location);return
    source=Path(sys.argv[3]);out=Path(sys.argv[4])
    if not source.is_file() or source.resolve()==out.resolve(): raise ValueError('输入文件缺失或与结果路径相同')
    if action=='shots': data={'shots':detect(source)}
    elif action=='ocr': data={'lines':ocr(source)}
    elif action=='audio': data=analyze(source)
    elif action=='transcribe': data=transcribe(source,location/'model')
    else: raise ValueError('未知的工具')
    write_report(out,{'action':action,'source':source.name,**data})

if __name__=='__main__':
    try: main()
    except Exception as exc:
        print(str(exc),file=sys.stderr);sys.exit(1)
