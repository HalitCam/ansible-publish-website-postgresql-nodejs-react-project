import React from "react";
import cw from "../assets/logo_blog.png";
import "./style.css";


const Header = () => {
  return (
    <div>
      <div className="text-center">
        <img src={cw} alt="my-logo" className="cw" />
        <h6 className="text-center mt-5">
          This app has been developed by Halit Cam.
        </h6>
        <h1 className="text-center mt-5 header-text">Halits Todos</h1>
      </div>
    </div>
  );
};

export default Header;
