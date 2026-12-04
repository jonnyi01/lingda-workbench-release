import React from 'react';
import {AbsoluteFill, Composition, registerRoot, useCurrentFrame, useVideoConfig, interpolate} from 'remotion';

const defaults = {title: '门店精选', price: '99 元', subtitle: '双人套餐', width: 1080, height: 1920, frames: 75};

function Offer({title, price, subtitle}) {
  const frame = useCurrentFrame();
  const {width, height} = useVideoConfig();
  const progress = interpolate(frame, [0, 12], [0, 1], {extrapolateRight: 'clamp'});
  return <AbsoluteFill style={{background: '#14110e', color: '#f6eddb', fontFamily: 'Microsoft YaHei, sans-serif', justifyContent: 'center', padding: width * .08}}>
    <div style={{opacity: .82, fontSize: width * .045}}>{title}</div>
    <div style={{transform: 'translateY(' + (1 - progress) * height * .035 + 'px)', opacity: .2 + progress * .8, color: '#e7bc77', fontWeight: 700, fontSize: width * .145}}>{price}</div>
    <div style={{fontSize: width * .06}}>{subtitle}</div>
  </AbsoluteFill>;
}

function Root() {
  return <Composition id="Offer" component={Offer} width={1080} height={1920} fps={25} durationInFrames={75} defaultProps={defaults}
    calculateMetadata={({props}) => ({width: props.width, height: props.height, durationInFrames: props.frames})}/>;
}
registerRoot(Root);
